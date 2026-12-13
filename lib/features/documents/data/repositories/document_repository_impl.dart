import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/repositories/document_repository.dart';
import '../datasources/document_storage_datasource.dart';
import '../models/document.dart';

class DocumentRepositoryImpl implements DocumentRepositoryContract {
  DocumentRepositoryImpl(this._dataSource, this._storageDataSource);

  final DocumentRepository _dataSource;
  final DocumentStorageDataSource _storageDataSource;

  @override
  List<StudyDocument> get documents => _dataSource.documents;

  @override
  List<StudyDocument> get savedOrDownloaded => _dataSource.savedOrDownloaded;

  @override
  List<StudyDocument> get savedDocuments => _dataSource.savedDocuments;

  @override
  StudyDocument? findById(String id) => _dataSource.findById(id);

  @override
  Future<StudyDocument?> getById(String id) => _dataSource.getById(id);

  @override
  void markDownloaded(String id) => _dataSource.markDownloaded(id);

  @override
  void saveToLibrary(String id) => _dataSource.saveToLibrary(id);

  @override
  void toggleSaved(String id) => _dataSource.toggleSaved(id);

  @override
  void updateProgress(String id, double progress) =>
      _dataSource.updateProgress(id, progress);

  @override
  Future<StudyDocument> uploadDocument({
    required String title,
    required String subject,
    required String fileName,
    required String fileType,
    required Uint8List bytes,
  }) => _dataSource.uploadDocument(
    title: title,
    subject: subject,
    fileName: fileName,
    fileType: fileType,
    bytes: bytes,
  );

  @override
  Future<void> deleteDocument(String id) => _dataSource.deleteDocument(id);

  @override
  Future<String> getSignedUrl(String id) => _dataSource.getSignedUrl(id);

  @override
  Future<Uint8List?> getDocumentBytes(String id) async {
    final document = _dataSource.findById(id);
    if (document == null) return null;
    final ownerId = Supabase.instance.client.auth.currentUser?.id;
    if (ownerId == null) return null;
    return _storageDataSource.getOnlineOrCached(
      ownerId: ownerId,
      documentId: id,
      filePath: document.filePath,
    );
  }

  @override
  Future<Uint8List> downloadDocumentBytes(
    String id, {
    required void Function(double progress) onProgress,
  }) async {
    final document = _dataSource.findById(id);
    final filePath = document?.filePath;
    if (filePath == null || filePath.isEmpty) {
      throw StateError('Tài liệu này chưa có file trên máy chủ.');
    }
    return _storageDataSource.downloadWithProgress(
      filePath: filePath,
      onProgress: onProgress,
    );
  }

  @override
  Future<void> recordDownload(String id) => _dataSource.recordDownload(id);

  @override
  Future<void> updateDocumentPageCount(String id, int pageCount) =>
      _dataSource.updateDocumentPageCount(id, pageCount);

  @override
  Future<void> downloadDocument(String id) async {
    final document = _dataSource.findById(id);
    if (document == null ||
        document.filePath == null ||
        document.filePath!.isEmpty) {
      throw StateError('Tài liệu này chưa có file trên máy chủ.');
    }
    final ownerId = Supabase.instance.client.auth.currentUser?.id;
    if (ownerId == null) {
      throw StateError('Vui lòng đăng nhập để tải tài liệu.');
    }
    await _storageDataSource.downloadAndCache(
      ownerId: ownerId,
      documentId: id,
      filePath: document.filePath!,
      document: document,
    );
  }

  @override
  Future<void> cacheDownloadedDocument(String id, Uint8List bytes) async {
    final document = _dataSource.findById(id);
    if (document == null ||
        document.filePath == null ||
        document.filePath!.isEmpty) {
      throw StateError('Tài liệu này chưa có file trên máy chủ.');
    }
    final ownerId = Supabase.instance.client.auth.currentUser?.id;
    if (ownerId == null) {
      throw StateError('Vui lòng đăng nhập để tải tài liệu.');
    }
    await _storageDataSource.downloadAndCache(
      ownerId: ownerId,
      documentId: id,
      filePath: document.filePath!,
      document: document,
      bytes: bytes,
    );
  }

  @override
  Future<void> updateReadingProgress({
    required String documentId,
    required int currentPage,
    required int totalPages,
  }) => _dataSource.updateReadingProgress(
    documentId: documentId,
    currentPage: currentPage,
    totalPages: totalPages,
  );

  @override
  Future<int?> getSavedReadingPage(String documentId) =>
      _dataSource.getSavedReadingPage(documentId);

  @override
  Future<void> recordReadingSession({
    required String documentId,
    required DateTime startedAt,
    required DateTime endedAt,
    required String clientEventId,
    bool startSync = true,
  }) => _dataSource.recordReadingSession(
    documentId: documentId,
    startedAt: startedAt,
    endedAt: endedAt,
    clientEventId: clientEventId,
    startSync: startSync,
  );
}
