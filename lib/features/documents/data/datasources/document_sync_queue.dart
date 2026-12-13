import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../local/documents_database.dart';
import '../models/document.dart';

class DocumentSyncQueue {
  DocumentSyncQueue({
    required this.client,
    required this.database,
    this.onMutationSynced,
    this.onProgressSynced,
  });

  final SupabaseClient client;
  final DocumentsDatabase database;
  final void Function(String documentId)? onMutationSynced;
  final void Function(String documentId, Map<String, dynamic> row)?
  onProgressSynced;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  void startAutoSync() {
    _connectivitySubscription ??= Connectivity().onConnectivityChanged.listen((
      results,
    ) {
      if (results.isNotEmpty && !results.contains(ConnectivityResult.none)) {
        unawaited(syncPending());
      }
    });
  }

  Future<void> dispose() async {
    await _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
  }

  Future<void> enqueue(StudyDocument document) {
    final ownerId = client.auth.currentUser?.id;
    if (ownerId == null) {
      throw StateError(
        'An authenticated account is required to queue changes.',
      );
    }
    return database.enqueueSyncOperation(
      ownerId: ownerId,
      entityType: 'document_progress',
      entityId: document.id,
      operation: 'upsert',
      payload: jsonEncode({
        'document_id': document.id,
        'progress': document.progress,
        'is_saved': document.isSaved,
        'is_downloaded': document.isDownloaded,
        'document_title_snapshot': document.title,
        'document_subject_snapshot': document.subject,
        'document_category_snapshot': document.category.name,
      }),
      updatedAt: DateTime.now().toUtc(),
    );
  }

  Future<void> enqueueReadingProgress({
    required String ownerId,
    required String documentId,
    required int currentPage,
    required int totalPages,
    required DateTime savedAt,
  }) {
    return database.enqueueSyncOperation(
      ownerId: ownerId,
      entityType: 'reading_progress',
      entityId: documentId,
      operation: 'save',
      payload: jsonEncode({
        'document_id': documentId,
        'current_page': currentPage,
        'total_pages': totalPages,
        'last_opened_at': savedAt.toUtc().toIso8601String(),
      }),
      updatedAt: savedAt.toUtc(),
    );
  }

  Future<int?> getPendingReadingPage(String documentId) async {
    final ownerId = client.auth.currentUser?.id;
    if (ownerId == null) return null;
    final operations = await database.getPendingSyncOperations(ownerId);
    for (final operation in operations.reversed) {
      if (operation.entityType != 'reading_progress' ||
          operation.entityId != documentId) {
        continue;
      }
      final payload = Map<String, dynamic>.from(
        jsonDecode(operation.payload) as Map,
      );
      return (payload['current_page'] as num?)?.toInt();
    }
    return null;
  }

  Future<void> syncPending() async {
    final userId = client.auth.currentUser?.id;
    if (userId == null) return;

    final now = DateTime.now().toUtc();
    final operations = (await database.getPendingSyncOperations(userId))
        .where(
          (operation) =>
              operation.nextRetryAt == null ||
              !operation.nextRetryAt!.isAfter(now),
        )
        .toList(growable: false);
    for (final operation in operations) {
      if (client.auth.currentUser?.id != operation.ownerId) return;
      try {
        final payload = Map<String, dynamic>.from(
          jsonDecode(operation.payload) as Map,
        );
        if (operation.entityType == 'reading_progress') {
          final result = await client.rpc(
            'save_reading_progress',
            params: {
              'p_document_id': operation.entityId,
              'p_current_page': payload['current_page'],
              'p_total_pages': payload['total_pages'],
              'p_saved_at': payload['last_opened_at'],
            },
          );
          final row = result is Map
              ? Map<String, dynamic>.from(result)
              : result is List && result.isNotEmpty && result.first is Map
              ? Map<String, dynamic>.from(result.first as Map)
              : null;
          if (row != null) onProgressSynced?.call(operation.entityId, row);
        } else {
          await client.from('document_progress').upsert({
            ...payload,
            'owner_id': operation.ownerId,
            'updated_at': operation.updatedAt.toIso8601String(),
          }, onConflict: 'owner_id,document_id');
        }
        await database.removeSyncOperation(operation.id);
        if (operation.entityType == 'document_progress') {
          onMutationSynced?.call(operation.entityId);
        }
      } catch (_) {
        await database.markSyncOperationFailed(
          operation.id,
          attempts: operation.attempts,
        );
      }
    }
  }
}
