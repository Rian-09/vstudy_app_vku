import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../progress/data/datasources/study_activity_sync_service.dart';
import '../datasources/document_sync_queue.dart';

class ReadingProgressSave {
  const ReadingProgressSave({
    required this.currentPage,
    required this.totalPages,
    required this.lastOpenedAt,
  });

  final int currentPage;
  final int totalPages;
  final DateTime lastOpenedAt;
}

DateTime clampProgressTimestamp(DateTime incoming, DateTime serverNow) {
  final utcNow = serverNow.toUtc();
  final utcIncoming = incoming.toUtc();
  return utcIncoming.isAfter(utcNow.add(const Duration(minutes: 5)))
      ? utcNow
      : utcIncoming;
}

bool incomingProgressWins({
  required DateTime incomingTimestamp,
  required int incomingPage,
  required DateTime storedTimestamp,
  required int storedPage,
}) {
  final timestampOrder = incomingTimestamp.compareTo(storedTimestamp);
  return timestampOrder > 0 ||
      (timestampOrder == 0 && incomingPage > storedPage);
}

int normalizeCurrentPage({required int currentPage, required int totalPages}) {
  if (currentPage < 0 || totalPages < 0) {
    throw ArgumentError('Page values cannot be negative.');
  }
  return totalPages > 0 ? currentPage.clamp(0, totalPages) : currentPage;
}

class ProgressRepository {
  const ProgressRepository(this._client);

  final SupabaseClient _client;

  Future<List<Map<String, dynamic>>> getReadingProgress() async {
    final userId = _requireUserId();
    final rows = await _client
        .from('reading_progress')
        .select(
          'document_id, current_page, total_pages, percent, is_finished, last_opened_at',
        )
        .eq('user_id', userId)
        .order('last_opened_at', ascending: false);
    return (rows as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  Future<List<Map<String, dynamic>>> getContinueReading({int limit = 3}) async {
    final userId = _requireUserId();
    final rows = await _client
        .from('reading_progress')
        .select('*, documents(*)')
        .eq('user_id', userId)
        .gt('percent', 0)
        .lt('percent', 100)
        .order('last_opened_at', ascending: false)
        .limit(limit);
    return (rows as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  Future<int?> getSavedReadingPage(
    String documentId, {
    DocumentSyncQueue? syncQueue,
  }) async {
    final userId = _requireUserId();
    try {
      final row = await _client
          .from('reading_progress')
          .select('current_page')
          .eq('user_id', userId)
          .eq('document_id', documentId)
          .maybeSingle();
      return (row?['current_page'] as num?)?.toInt();
    } catch (_) {
      return syncQueue?.getPendingReadingPage(documentId);
    }
  }

  Future<Map<String, dynamic>?> saveReadingProgress({
    required String documentId,
    required int currentPage,
    required int totalPages,
    DocumentSyncQueue? syncQueue,
    DateTime? savedAt,
  }) async {
    final userId = _requireUserId();
    final save = ReadingProgressSave(
      currentPage: normalizeCurrentPage(
        currentPage: currentPage,
        totalPages: totalPages,
      ),
      totalPages: totalPages,
      lastOpenedAt: (savedAt ?? DateTime.now()).toUtc(),
    );
    try {
      final result = await _client.rpc(
        'save_reading_progress',
        params: {
          'p_document_id': documentId,
          'p_current_page': save.currentPage,
          'p_total_pages': save.totalPages,
          'p_saved_at': save.lastOpenedAt.toIso8601String(),
        },
      );
      if (result is Map) return Map<String, dynamic>.from(result);
      if (result is List && result.isNotEmpty && result.first is Map) {
        return Map<String, dynamic>.from(result.first as Map);
      }
      return null;
    } catch (_) {
      if (syncQueue == null) rethrow;
      await syncQueue.enqueueReadingProgress(
        ownerId: userId,
        documentId: documentId,
        currentPage: save.currentPage,
        totalPages: save.totalPages,
        savedAt: save.lastOpenedAt,
      );
      return null;
    }
  }

  Future<void> recordSession({
    required String documentId,
    required String subject,
    required DateTime startedAt,
    required DateTime endedAt,
    required String clientEventId,
    bool startSync = true,
  }) async {
    await StudyActivitySyncService.instance.recordStudyInterval(
      activityType: 'read',
      documentId: documentId,
      subject: subject,
      startedAt: startedAt,
      endedAt: endedAt,
      clientEventId: clientEventId,
      startSync: startSync,
    );
  }

  String _requireUserId() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw StateError('Vui lòng đăng nhập để tiếp tục.');
    return userId;
  }
}
