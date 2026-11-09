import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../domain/entities/schedule_event.dart';

class ScheduleLocalDataSource {
  const ScheduleLocalDataSource(this._database);

  static const _entityType = 'schedule_event';
  static const _upsertOperation = 'upsert';
  static const _deleteOperation = 'delete';

  final AppDatabase _database;

  Future<List<ScheduleEvent>> getEvents(String ownerId) async {
    final rows = await (_database.select(_database.cachedScheduleEvents)
      ..where((row) => row.ownerId.equals(ownerId))
      ..orderBy([(row) => OrderingTerm.asc(row.updatedAt)])).get();
    return rows.map(_decodeEvent).toList(growable: false);
  }

  Future<ScheduleEvent?> getEventById(String ownerId, String id) async {
    final row =
        await (_database.select(_database.cachedScheduleEvents)
              ..where((event) =>
                  event.ownerId.equals(ownerId) & event.id.equals(id)))
            .getSingleOrNull();
    return row == null ? null : _decodeEvent(row);
  }

  Future<PendingSyncOperation?> getOperation(String ownerId, String eventId) =>
      (_database.select(_database.pendingSyncOperations)..where(
        (operation) =>
            operation.ownerId.equals(ownerId) &
            operation.entityType.equals(_entityType) &
            operation.entityId.equals(eventId),
      )).getSingleOrNull();

  Future<List<PendingSyncOperation>> getDueOperations(String ownerId) async {
    final now = DateTime.now();
    final operations =
        await (_database.select(_database.pendingSyncOperations)
              ..where(
                (operation) =>
                    operation.ownerId.equals(ownerId) &
                    operation.entityType.equals(_entityType),
              )
              ..orderBy([(operation) => OrderingTerm.asc(operation.updatedAt)]))
            .get();
    return operations
        .where(
          (operation) =>
              operation.nextAttemptAt == null ||
              !operation.nextAttemptAt!.isAfter(now),
        )
        .toList(growable: false);
  }

  ScheduleEvent decodeEventPayload(String payloadJson) =>
      _decodePayload(payloadJson, 'pending');

  Future<void> savePendingEvent(String ownerId, ScheduleEvent event) async {
    final timestamp = DateTime.now().toUtc();
    final pendingEvent = event.copyWith(
      updatedAt: timestamp,
      isSynced: false,
    );
    final payload = jsonEncode(_encodeEvent(pendingEvent));

    await _database.transaction(() async {
      await _database.into(_database.cachedScheduleEvents).insertOnConflictUpdate(
        CachedScheduleEventsCompanion.insert(
          id: event.id,
          ownerId: ownerId,
          payloadJson: payload,
          updatedAt: timestamp,
          syncStatus: const Value('pending'),
        ),
      );
      await _removeOperations(ownerId, event.id);
      await _database.into(_database.pendingSyncOperations).insert(
        PendingSyncOperationsCompanion.insert(
          ownerId: ownerId,
          entityType: _entityType,
          entityId: event.id,
          operation: _upsertOperation,
          payloadJson: Value(payload),
          updatedAt: timestamp,
        ),
      );
    });
  }

  Future<void> saveRemoteEvent(String ownerId, ScheduleEvent event) async {
    final syncedEvent = event.copyWith(isSynced: true);
    final timestamp = syncedEvent.updatedAt ?? DateTime.now().toUtc();
    await _database.transaction(() async {
      await _database.into(_database.cachedScheduleEvents).insertOnConflictUpdate(
        CachedScheduleEventsCompanion.insert(
          id: syncedEvent.id,
          ownerId: ownerId,
          payloadJson: jsonEncode(_encodeEvent(syncedEvent)),
          updatedAt: timestamp,
          syncStatus: const Value('synced'),
        ),
      );
      await _removeOperations(ownerId, event.id);
    });
  }

  Future<void> deletePendingEvent(String ownerId, String eventId) async {
    final timestamp = DateTime.now().toUtc();
    await _database.transaction(() async {
      await (_database.delete(_database.cachedScheduleEvents)
        ..where((event) =>
            event.ownerId.equals(ownerId) & event.id.equals(eventId))).go();
      await _removeOperations(ownerId, eventId);
      await _database.into(_database.pendingSyncOperations).insert(
        PendingSyncOperationsCompanion.insert(
          ownerId: ownerId,
          entityType: _entityType,
          entityId: eventId,
          operation: _deleteOperation,
          updatedAt: timestamp,
        ),
      );
    });
  }

  Future<void> removeEvent(String ownerId, String eventId) =>
      (_database.delete(_database.cachedScheduleEvents)
        ..where((event) =>
            event.ownerId.equals(ownerId) & event.id.equals(eventId))).go();

  Future<void> removeEventsMissingFromRemote(
    String ownerId,
    Set<String> remoteIds,
  ) async {
    final rows = await (_database.select(_database.cachedScheduleEvents)
      ..where((event) => event.ownerId.equals(ownerId))).get();
    for (final row in rows) {
      if (row.syncStatus == 'synced' && !remoteIds.contains(row.id)) {
        await removeEvent(ownerId, row.id);
      }
    }
  }

  Future<void> removeOperation(int operationId) =>
      (_database.delete(_database.pendingSyncOperations)
        ..where((operation) => operation.id.equals(operationId))).go();

  Future<void> recordFailure(
    PendingSyncOperation operation,
    Object error,
  ) async {
    final attempts = operation.attempts + 1;
    final seconds = 1 << attempts.clamp(1, 8).toInt();
    await (_database.update(_database.pendingSyncOperations)
      ..where((row) => row.id.equals(operation.id))).write(
      PendingSyncOperationsCompanion(
        attempts: Value(attempts),
        lastError: Value(error.toString()),
        nextAttemptAt: Value(
          DateTime.now().add(Duration(seconds: seconds)),
        ),
      ),
    );
  }

  Future<void> _removeOperations(String ownerId, String eventId) =>
      (_database.delete(_database.pendingSyncOperations)
        ..where((operation) =>
            operation.ownerId.equals(ownerId) &
            operation.entityType.equals(_entityType) &
            operation.entityId.equals(eventId))).go();

  ScheduleEvent _decodeEvent(CachedScheduleEvent row) {
    return _decodePayload(row.payloadJson, row.syncStatus);
  }

  ScheduleEvent _decodePayload(String payloadJson, String syncStatus) {
    final json = Map<String, dynamic>.from(
      jsonDecode(payloadJson) as Map,
    );
    return ScheduleEvent(
      id: json['id'] as String,
      title: json['title'] as String,
      subject: json['subject'] as String,
      type: ScheduleEventType.values.byName(json['type'] as String),
      format: ScheduleEventFormat.values.byName(json['format'] as String),
      startsAt: DateTime.parse(json['startsAt'] as String).toLocal(),
      endsAt: DateTime.parse(json['endsAt'] as String).toLocal(),
      location: json['location'] as String,
      note: json['note'] as String,
      repeat: json['repeat'] as String,
      reminder: json['reminder'] as String,
      checklist: (json['checklist'] as List).cast<String>(),
      status: ScheduleEventStatus.values.byName(json['status'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String).toLocal(),
      isSynced: syncStatus == 'synced',
    );
  }

  Map<String, Object> _encodeEvent(ScheduleEvent event) => {
    'id': event.id,
    'title': event.title,
    'subject': event.subject,
    'type': event.type.name,
    'format': event.format.name,
    'startsAt': event.startsAt.toUtc().toIso8601String(),
    'endsAt': event.endsAt.toUtc().toIso8601String(),
    'location': event.location,
    'note': event.note,
    'repeat': event.repeat,
    'reminder': event.reminder,
    'checklist': event.checklist,
    'status': event.status.name,
    'updatedAt': (event.updatedAt ?? DateTime.now()).toUtc().toIso8601String(),
  };
}
