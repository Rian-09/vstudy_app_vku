import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../datasources/document_remote_datasource.dart';
import '../datasources/document_sync_queue.dart';
import '../local/documents_database.dart';
import '../repositories/progress_repository.dart';

@immutable
class StudyDocument {
  const StudyDocument({
    required this.id,
    required this.title,
    required this.subject,
    required this.author,
    required this.type,
    required this.size,
    required this.pages,
    required this.thumbnail,
    required this.isDownloaded,
    required this.isSaved,
    required this.progress,
    required this.category,
    required this.downloads,
    required this.updatedAt,
    this.isAvailable = true,
    this.syncStatus = DocumentSyncStatus.synced,
    this.syncError,
    this.filePath,
    this.userId,
    this.lastReadAt,
  });

  final String id;
  final String title;
  final String subject;
  final String author;
  final String type;
  final String size;
  final int pages;
  final String thumbnail;
  final bool isDownloaded;
  final bool isSaved;
  final double progress;
  final DocumentCategory category;
  final int downloads;
  final String updatedAt;
  final bool isAvailable;
  final DocumentSyncStatus syncStatus;
  final String? syncError;
  final String? filePath;
  final String? userId;
  final DateTime? lastReadAt;

  factory StudyDocument.fromSupabase(Map<String, dynamic> json) {
    final subject = json['subjects'];
    final joinedSubject = subject is Map ? subject['name'] as String? : null;
    final subjectName =
        (json['subject'] as String?) ?? joinedSubject ?? 'Chưa phân loại';
    final categoryValue = json['category'] as String?;
    final category = categoryValue == 'course'
        ? DocumentCategory.course
        : DocumentCategory.exam;
    final fileType = (json['file_type'] as String? ?? 'Tài liệu').toUpperCase();
    final updatedAtValue = json['updated_at'] as String?;
    final updatedAt = updatedAtValue == null
        ? ''
        : _formatDate(DateTime.tryParse(updatedAtValue));

    return StudyDocument(
      id: json['id'] as String,
      title: json['title'] as String? ?? 'Tài liệu chưa đặt tên',
      subject: subjectName,
      author: 'V-Study',
      type: fileType,
      size: _formatSize(json['file_size'] ?? json['file_size_bytes']),
      pages: (json['page_count'] as num?)?.toInt() ?? 0,
      thumbnail: category == DocumentCategory.course
          ? 'assets/images/documents/slide_history.png'
          : 'assets/images/documents/exam_history.png',
      isDownloaded: false,
      isSaved: false,
      progress: 0,
      category: category,
      downloads: (json['download_count'] as num?)?.toInt() ?? 0,
      updatedAt: updatedAt,
      isAvailable: json['deleted_at'] == null,
      filePath: json['file_path'] as String?,
      userId: json['user_id'] as String?,
    );
  }

  factory StudyDocument.fromCache(CachedDocument row) {
    final category = row.category == 'course'
        ? DocumentCategory.course
        : DocumentCategory.exam;
    return StudyDocument(
      id: row.id,
      title: row.title ?? 'Tài liệu đã tải',
      subject: row.subject ?? 'Chưa phân loại',
      author: row.author ?? 'V-Study',
      type: row.type ?? 'PDF',
      size: row.size ?? '—',
      pages: row.pages ?? 0,
      thumbnail: row.thumbnail ?? 'assets/images/documents/exam_history.png',
      isDownloaded: row.bytes.isNotEmpty,
      isSaved: row.isSaved,
      progress: row.progress,
      category: category,
      downloads: row.downloads ?? 0,
      updatedAt: row.updatedAt ?? '',
      isAvailable: true,
      filePath: row.filePath,
    );
  }

  factory StudyDocument.fromLocalJson(Map<String, dynamic> json) {
    final category = json['category'] == 'course'
        ? DocumentCategory.course
        : DocumentCategory.exam;
    return StudyDocument(
      id: json['id'] as String,
      title: json['title'] as String? ?? 'Tài liệu đã lưu',
      subject: json['subject'] as String? ?? 'Chưa phân loại',
      author: json['author'] as String? ?? 'V-Study',
      type: json['type'] as String? ?? 'PDF',
      size: json['size'] as String? ?? '—',
      pages: (json['pages'] as num?)?.toInt() ?? 0,
      thumbnail:
          json['thumbnail'] as String? ??
          (category == DocumentCategory.course
              ? 'assets/images/documents/slide_history.png'
              : 'assets/images/documents/exam_history.png'),
      isDownloaded: false,
      isSaved: json['isSaved'] as bool? ?? false,
      progress: (json['progress'] as num?)?.toDouble() ?? 0,
      category: category,
      downloads: (json['downloads'] as num?)?.toInt() ?? 0,
      updatedAt: json['updatedAt'] as String? ?? '',
      isAvailable: json['isAvailable'] as bool? ?? true,
      filePath: json['filePath'] as String?,
      userId: json['userId'] as String?,
      lastReadAt: DateTime.tryParse(json['lastReadAt'] as String? ?? ''),
    );
  }

  Map<String, dynamic> toLocalJson() => {
    'id': id,
    'title': title,
    'subject': subject,
    'author': author,
    'type': type,
    'size': size,
    'pages': pages,
    'thumbnail': thumbnail,
    'isSaved': isSaved,
    'progress': progress,
    'category': category.name,
    'downloads': downloads,
    'updatedAt': updatedAt,
    'isAvailable': isAvailable,
    'filePath': filePath,
    'userId': userId,
    'lastReadAt': lastReadAt?.toIso8601String(),
  };

  StudyDocument copyWith({
    bool? isDownloaded,
    bool? isSaved,
    double? progress,
    int? pages,
    String? filePath,
    String? userId,
    bool? isAvailable,
    int? downloads,
    String? size,
    DateTime? lastReadAt,
    DocumentSyncStatus? syncStatus,
    String? syncError,
    bool clearSyncError = false,
  }) {
    return StudyDocument(
      id: id,
      title: title,
      subject: subject,
      author: author,
      type: type,
      size: size ?? this.size,
      pages: pages ?? this.pages,
      thumbnail: thumbnail,
      isDownloaded: isDownloaded ?? this.isDownloaded,
      isSaved: isSaved ?? this.isSaved,
      progress: progress ?? this.progress,
      category: category,
      downloads: downloads ?? this.downloads,
      updatedAt: updatedAt,
      isAvailable: isAvailable ?? this.isAvailable,
      syncStatus: syncStatus ?? this.syncStatus,
      syncError: clearSyncError ? null : syncError ?? this.syncError,
      filePath: filePath ?? this.filePath,
      userId: userId ?? this.userId,
      lastReadAt: lastReadAt ?? this.lastReadAt,
    );
  }

  static String _formatSize(Object? bytes) {
    final value = (bytes as num?)?.toDouble();
    if (value == null || value <= 0) {
      return '—';
    }
    if (value >= 1024 * 1024) {
      return '${(value / 1024 / 1024).toStringAsFixed(1)}MB';
    }
    return '${(value / 1024).toStringAsFixed(0)}KB';
  }

  static String _formatDate(DateTime? date) {
    if (date == null) {
      return '';
    }
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}

enum DocumentCategory { course, exam }

enum DocumentSyncStatus { synced, pending, failed }

typedef UserDocumentsLoader = Future<List<StudyDocument>> Function(
  String userId,
);
typedef UserDocumentRowsLoader = Future<List<Map<String, dynamic>>> Function(
  String userId,
);
typedef UserCachedIdsLoader = Future<Set<String>> Function(String userId);

class DocumentRepository extends ChangeNotifier {
  DocumentRepository._()
    : _documents = [],
      _documentsLoader = null,
      _libraryStateLoader = null,
      _progressLoader = null,
      _cachedDocumentIdsLoader = null,
      _mutationEnqueuer = null;

  @visibleForTesting
  DocumentRepository.forTesting({
    List<StudyDocument> initialDocuments = const [],
    UserDocumentsLoader? documentsLoader,
    UserDocumentRowsLoader? libraryStateLoader,
    UserDocumentRowsLoader? progressLoader,
    UserCachedIdsLoader? cachedDocumentIdsLoader,
    Future<void> Function(StudyDocument document)? mutationEnqueuer,
  }) : _documents = List.of(initialDocuments),
       // ignore: prefer_initializing_formals -- public test API uses descriptive parameter names
       _documentsLoader = documentsLoader,
       // ignore: prefer_initializing_formals -- public test API uses descriptive parameter names
       _libraryStateLoader = libraryStateLoader,
       // ignore: prefer_initializing_formals -- public test API uses descriptive parameter names
       _progressLoader = progressLoader,
       // ignore: prefer_initializing_formals -- public test API uses descriptive parameter names
       _cachedDocumentIdsLoader = cachedDocumentIdsLoader,
       // ignore: prefer_initializing_formals -- public test API uses descriptive parameter names
       _mutationEnqueuer = mutationEnqueuer;

  static final DocumentRepository instance = DocumentRepository._();

  final List<StudyDocument> _documents;
  final UserDocumentsLoader? _documentsLoader;
  final UserDocumentRowsLoader? _libraryStateLoader;
  final UserDocumentRowsLoader? _progressLoader;
  final UserCachedIdsLoader? _cachedDocumentIdsLoader;
  final Future<void> Function(StudyDocument document)? _mutationEnqueuer;
  final List<StudyDocument> _continueReadingDocuments = [];
  final List<StudyDocument> _recentlyReadDocuments = [];
  bool isLoading = false;
  String? loadError;

  Future<void> hydrateFromSupabase() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      _documents.clear();
      _continueReadingDocuments.clear();
      _recentlyReadDocuments.clear();
      notifyListeners();
      return;
    }
    await hydrateForUser(userId);
  }

  @visibleForTesting
  Future<void> hydrateForUser(String userId) async {
    isLoading = true;
    loadError = null;
    notifyListeners();
    try {
      final needsSupabaseClient =
          _documentsLoader == null ||
          _progressLoader == null ||
          _libraryStateLoader == null;
      final client = needsSupabaseClient ? Supabase.instance.client : null;
      final remote = _documentsLoader == null
          ? await DocumentRemoteDataSource(client!).fetchDocuments()
          : await _documentsLoader(userId);
      final secondaryLoadErrors = <String>[];
      var progressRows = <Map<String, dynamic>>[];
      try {
        progressRows = _progressLoader == null
            ? await ProgressRepository(client!).getReadingProgress()
            : await _progressLoader(userId);
      } catch (error) {
        secondaryLoadErrors.add('reading_progress: $error');
      }
      var libraryRows = <Map<String, dynamic>>[];
      try {
        libraryRows = _libraryStateLoader == null
            ? (await client!
                      .from('document_progress')
                      .select(
                        'document_id, is_saved, is_downloaded, document_title_snapshot, document_subject_snapshot, document_category_snapshot, updated_at',
                      )
                      .eq('owner_id', userId))
                  .map((row) => Map<String, dynamic>.from(row as Map))
                  .toList(growable: false)
            : await _libraryStateLoader(userId);
      } catch (error) {
        secondaryLoadErrors.add('document_progress: $error');
      }
      final libraryByDocument = {
        for (final row in libraryRows) row['document_id'] as String: row,
      };
      final progressByDocument = {
        for (final row in progressRows) row['document_id'] as String: row,
      };
      final pendingDocumentIds = <String>{};
      var cachedFileIds = <String>{};
      try {
        final cacheIdsLoader = _cachedDocumentIdsLoader;
        final cachedIds = cacheIdsLoader == null
            ? await DocumentsDatabase.instance.cachedDocumentIds(userId)
            : await cacheIdsLoader(userId);
        cachedFileIds = cachedIds;
        final operations = await DocumentsDatabase.instance
            .getPendingSyncOperations(userId);
        for (final operation in operations) {
          if (operation.entityType != 'document_progress' &&
              operation.entityType != 'reading_progress') {
            continue;
          }
          pendingDocumentIds.add(operation.entityId);
        }
      } catch (_) {
        // Remote state still works if the local outbox is unavailable.
      }

      final uniqueDocuments = <String, StudyDocument>{};
      for (final document in remote) {
        final existing = uniqueDocuments[document.id];
        if (existing == null ||
            (existing.filePath == null && document.filePath != null)) {
          uniqueDocuments[document.id] = document;
        }
      }
      _documents
        ..clear()
        ..addAll(
          uniqueDocuments.values.map((document) {
            final progress = progressByDocument[document.id];
            final library = libraryByDocument[document.id];
            final percent = (progress?['percent'] as num?)?.toDouble();
            return document.copyWith(
              // The server flag means this account previously requested a
              // download; only local bytes make the file available offline.
              isDownloaded: cachedFileIds.contains(document.id),
              progress: percent == null ? 0 : (percent / 100).clamp(0, 1),
              pages:
                  (progress?['total_pages'] as num?)?.toInt() ?? document.pages,
              isSaved: library?['is_saved'] == true,
              syncStatus: pendingDocumentIds.contains(document.id)
                  ? DocumentSyncStatus.pending
                  : DocumentSyncStatus.synced,
            );
          }),
        );
      try {
        await _persistLocalDocumentMetadata(userId, _documents);
      } catch (_) {
        // Online documents remain usable if local metadata storage is full.
      }
      final availableIds = uniqueDocuments.keys.toSet();
      for (final library in libraryRows) {
        final documentId = library['document_id'] as String;
        if (availableIds.contains(documentId)) continue;
        final progress = progressByDocument[documentId];
        final categoryValue = library['document_category_snapshot'] as String?;
        final category = categoryValue == 'course'
            ? DocumentCategory.course
            : DocumentCategory.exam;
        final percent = (progress?['percent'] as num?)?.toDouble() ?? 0;
        _documents.add(
          StudyDocument(
            id: documentId,
            title:
                library['document_title_snapshot'] as String? ??
                'Tài liệu không còn khả dụng',
            subject:
                library['document_subject_snapshot'] as String? ??
                'Chưa phân loại',
            author: 'V-Study',
            type: 'PDF',
            size: '—',
            pages: (progress?['total_pages'] as num?)?.toInt() ?? 0,
            thumbnail: category == DocumentCategory.course
                ? 'assets/images/documents/slide_history.png'
                : 'assets/images/documents/exam_history.png',
            isDownloaded: cachedFileIds.contains(documentId),
            isSaved: library['is_saved'] == true,
            syncStatus: pendingDocumentIds.contains(documentId)
                ? DocumentSyncStatus.pending
                : DocumentSyncStatus.synced,
            progress: (percent / 100).clamp(0, 1),
            category: category,
            downloads: 0,
            updatedAt: library['updated_at'] as String? ?? '',
            isAvailable: false,
          ),
        );
      }
      final documentsById = {
        for (final document in _documents) document.id: document,
      };
      _continueReadingDocuments
        ..clear()
        ..addAll(
          progressRows
              .where((row) {
                final percent = (row['percent'] as num?)?.toDouble() ?? 0;
                final document = documentsById[row['document_id']];
                return percent > 0 &&
                    percent < 100 &&
                    document?.isAvailable == true;
              })
              .map((row) {
                final document = documentsById[row['document_id']];
                if (document == null) return null;
                final percent = (row['percent'] as num).toDouble();
                return document.copyWith(
                  progress: percent / 100,
                  lastReadAt: DateTime.tryParse(
                    row['last_opened_at'] as String? ?? '',
                  )?.toLocal(),
                );
              })
              .whereType<StudyDocument>()
              .take(5),
        );
      _recentlyReadDocuments
        ..clear()
        ..addAll(
          progressRows
              .where((row) {
                final percent = (row['percent'] as num?)?.toDouble() ?? 0;
                final document = documentsById[row['document_id']];
                return percent > 0 && document?.isAvailable == true;
              })
              .map((row) {
                final document = documentsById[row['document_id']];
                if (document == null) return null;
                final percent = (row['percent'] as num).toDouble();
                return document.copyWith(
                  progress: (percent / 100).clamp(0, 1),
                  lastReadAt: DateTime.tryParse(
                    row['last_opened_at'] as String? ?? '',
                  )?.toLocal(),
                );
              })
              .whereType<StudyDocument>()
              .take(5),
        );
      loadError = secondaryLoadErrors.isEmpty
          ? null
          : 'Danh sách tài liệu đã tải, nhưng trạng thái tiến độ/yêu thích chưa tải được: ${secondaryLoadErrors.join('; ')}';
    } catch (error) {
      loadError = error.toString();
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> hydrateFromCache() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      _documents.clear();
      _continueReadingDocuments.clear();
      _recentlyReadDocuments.clear();
      notifyListeners();
      return;
    }
    final cached = await DocumentsDatabase.instance.getCachedDocuments(userId);
    final documentsById = <String, StudyDocument>{
      for (final row in cached)
        if (row.title != null) row.id: StudyDocument.fromCache(row),
    };
    final preferences = await SharedPreferences.getInstance();
    final metadata = preferences.getString(_localMetadataKey(userId));
    if (metadata != null) {
      try {
        final decoded = jsonDecode(metadata) as List;
        for (final raw in decoded) {
          final document = StudyDocument.fromLocalJson(
            Map<String, dynamic>.from(raw as Map),
          );
          final downloaded = documentsById[document.id];
          documentsById[document.id] = document.copyWith(
            isDownloaded: downloaded?.isDownloaded ?? false,
          );
        }
      } catch (_) {
        // Ignore corrupt metadata and keep valid downloaded files visible.
      }
    }
    final documents = documentsById.values.toList(growable: false);
    _documents
      ..clear()
      ..addAll(documents);
    _continueReadingDocuments.clear();
    _recentlyReadDocuments.clear();
    notifyListeners();
  }

  static String _localMetadataKey(String userId) =>
      'vstudy.documents.metadata.$userId';

  Future<void> _persistLocalDocumentMetadata(
    String userId,
    Iterable<StudyDocument> documents,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    final serialized = documents
        .map((document) => document.toLocalJson())
        .toList();
    await preferences.setString(
      _localMetadataKey(userId),
      jsonEncode(serialized),
    );
  }

  Future<StudyDocument> uploadDocument({
    required String title,
    required String subject,
    required String fileName,
    required String fileType,
    required Uint8List bytes,
  }) async {
    final uploaded = await DocumentRemoteDataSource(Supabase.instance.client)
        .uploadDocument(
          title: title,
          subject: subject,
          fileName: fileName,
          fileType: fileType,
          bytes: bytes,
        );
    // User submissions remain private until an admin publishes them. Keep
    // pending uploads out of the public document catalog in this session.
    return uploaded;
  }

  Future<void> deleteDocument(String id) async {
    final document = findById(id);
    if (document == null || document.userId == null) return;
    await DocumentRemoteDataSource(Supabase.instance.client)
        .deleteDocument(id: document.id, filePath: document.filePath);
    _documents.removeWhere((item) => item.id == id);
    _continueReadingDocuments.removeWhere((item) => item.id == id);
    notifyListeners();
  }

  Future<String> getSignedUrl(String id) async {
    final document = findById(id);
    if (document == null ||
        !document.isAvailable ||
        document.filePath == null) {
      throw StateError('Không tìm thấy đường dẫn tài liệu.');
    }
    return DocumentRemoteDataSource(Supabase.instance.client)
        .getSignedUrl(document.id);
  }

  Future<void> updateReadingProgress({
    required String documentId,
    required int currentPage,
    required int totalPages,
  }) async {
    final document = findById(documentId);
    if (document == null) return;
    final progress = totalPages == 0
        ? 0.0
        : (currentPage / totalPages).clamp(0, 1).toDouble();
    final index = _documents.indexWhere((item) => item.id == documentId);
    if (index >= 0) {
      _documents[index] = _documents[index].copyWith(
        progress: progress,
        pages: totalPages > 0 ? totalPages : null,
      );
      final updatedDocument = _documents[index];
      _continueReadingDocuments.removeWhere((item) => item.id == documentId);
      if (progress > 0 && progress < 1) {
        _continueReadingDocuments.insert(0, updatedDocument);
        if (_continueReadingDocuments.length > 3) {
          _continueReadingDocuments.removeLast();
        }
      }
      notifyListeners();
    }
    final authoritative = await ProgressRepository(Supabase.instance.client)
        .saveReadingProgress(
          documentId: documentId,
          currentPage: currentPage,
          totalPages: totalPages,
          syncQueue: _syncQueue,
        );
    if (authoritative != null) {
      _applyAuthoritativeProgress(documentId, authoritative);
    }
  }

  void _applyAuthoritativeProgress(
    String documentId,
    Map<String, dynamic> row,
  ) {
    final index = _documents.indexWhere((item) => item.id == documentId);
    if (index < 0) return;
    final percent = (row['percent'] as num?)?.toDouble();
    final totalPages = (row['total_pages'] as num?)?.toInt();
    _documents[index] = _documents[index].copyWith(
      progress: percent == null ? _documents[index].progress : percent / 100,
      pages: totalPages,
    );
    notifyListeners();
  }

  Future<int?> getSavedReadingPage(String documentId) {
    return ProgressRepository(Supabase.instance.client)
        .getSavedReadingPage(documentId, syncQueue: _syncQueue);
  }

  Future<void> recordReadingSession({
    required String documentId,
    required DateTime startedAt,
    required DateTime endedAt,
    required String clientEventId,
    bool startSync = true,
  }) async {
    final document = findById(documentId);
    if (document == null) return;
    await ProgressRepository(Supabase.instance.client).recordSession(
      documentId: documentId,
      subject: document.subject,
      startedAt: startedAt,
      endedAt: endedAt,
      clientEventId: clientEventId,
      startSync: startSync,
    );
  }

  Future<void> syncPendingChanges() async {
    try {
      await _syncQueue.syncPending();
    } catch (_) {
      // A missing connection keeps operations queued for the next login.
    }
  }

  List<StudyDocument> get documents => List.unmodifiable(_documents);
  List<StudyDocument> get continueReadingDocuments =>
      List.unmodifiable(_continueReadingDocuments);
  List<StudyDocument> get recentlyReadDocuments =>
      List.unmodifiable(_recentlyReadDocuments);

  List<StudyDocument> get savedOrDownloaded => List.unmodifiable(
    _documents.where((document) => document.isSaved || document.isDownloaded),
  );

  List<StudyDocument> get savedDocuments => List.unmodifiable(
    _documents.where((document) => document.isSaved && document.isAvailable),
  );

  StudyDocument? findById(String id) {
    for (final document in _documents) {
      if (document.id == id) return document;
    }
    return null;
  }

  Future<StudyDocument?> getById(String id) async {
    final cached = findById(id);
    if (cached != null) return cached;
    final row = await DocumentRemoteDataSource(Supabase.instance.client)
        .getById(id);
    if (row == null) return null;
    final document = StudyDocument.fromSupabase(row);
    _documents.add(document);
    notifyListeners();
    return document;
  }

  void markDownloaded(String id) =>
      _update(id, (document) => document.copyWith(isDownloaded: true));

  Future<void> recordDownload(String id) async {
    await Supabase.instance.client.rpc(
      'increment_document_download_count',
      params: {'p_document_id': id},
    );
    _update(
      id,
      (document) => document.copyWith(downloads: document.downloads + 1),
    );
  }

  Future<void> updateDocumentPageCount(String id, int pageCount) async {
    if (pageCount < 1) return;
    final index = _documents.indexWhere((document) => document.id == id);
    if (index < 0) return;
    var authoritativeCount = pageCount;
    try {
      final savedCount = await Supabase.instance.client.rpc(
        'set_published_document_page_count',
        params: {'p_document_id': id, 'p_page_count': pageCount},
      );
      if (savedCount is num && savedCount > 0) {
        authoritativeCount = savedCount.toInt();
      }
    } catch (_) {
      // The local viewer can still show the parsed value before the migration
      // has been applied to the remote database.
    }
    _documents[index] = _documents[index].copyWith(pages: authoritativeCount);
    notifyListeners();
  }

  void saveToLibrary(String id) =>
      _update(id, (document) => document.copyWith(isSaved: true));

  void toggleSaved(String id) =>
      _update(id, (document) => document.copyWith(isSaved: !document.isSaved));

  void updateProgress(String id, double progress) => _update(
    id,
    (document) => document.copyWith(progress: progress.clamp(0, 1).toDouble()),
  );

  void _update(
    String id,
    StudyDocument Function(StudyDocument document) update,
  ) {
    final index = _documents.indexWhere((document) => document.id == id);
    if (index < 0) return;
    _documents[index] = update(_documents[index])
        .copyWith(syncStatus: DocumentSyncStatus.pending, clearSyncError: true);
    notifyListeners();
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId != null) {
      unawaited(
        _persistLocalDocumentMetadata(userId, _documents).catchError((_) {}),
      );
    }
    unawaited(_enqueueSync(_documents[index]));
  }

  Future<void> _enqueueSync(StudyDocument document) async {
    try {
      final enqueuer = _mutationEnqueuer;
      if (enqueuer == null) {
        await _syncQueue.enqueue(document);
      } else {
        await enqueuer(document);
      }
    } catch (error) {
      final index = _documents.indexWhere((item) => item.id == document.id);
      if (index < 0) return;
      _documents[index] = _documents[index].copyWith(
        syncStatus: DocumentSyncStatus.failed,
        syncError: error.toString(),
      );
      notifyListeners();
    }
  }

  @visibleForTesting
  void markMutationSynced(String id) {
    final index = _documents.indexWhere((document) => document.id == id);
    if (index < 0) return;
    _documents[index] = _documents[index].copyWith(
      syncStatus: DocumentSyncStatus.synced,
      clearSyncError: true,
    );
    notifyListeners();
  }

  DocumentSyncQueue get _syncQueue => _queue ??= DocumentSyncQueue(
    client: Supabase.instance.client,
    database: DocumentsDatabase.instance,
    onMutationSynced: markMutationSynced,
    onProgressSynced: _applyAuthoritativeProgress,
  );

  DocumentSyncQueue? _queue;

  void startAutoSync() {
    try {
      _syncQueue.startAutoSync();
    } catch (_) {
      // Supabase may be intentionally disabled in local/test builds.
    }
  }

  Future<void> clearAccountState() async {
    _documents.clear();
    _continueReadingDocuments.clear();
    _recentlyReadDocuments.clear();
    loadError = null;
    await _queue?.dispose();
    _queue = null;
    notifyListeners();
  }
}
