import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/database/app_database.dart';
import 'package:flutter_application_1/features/schedule/data/datasources/schedule_local_datasource.dart';
import 'package:flutter_application_1/features/schedule/domain/entities/schedule_event.dart';

void main() {
  late AppDatabase database;
  late ScheduleLocalDataSource dataSource;

  setUp(() {
    database = AppDatabase(executor: NativeDatabase.memory());
    dataSource = ScheduleLocalDataSource(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('persists schedule locally with a pending upsert operation', () async {
    await dataSource.savePendingEvent('owner-1', _event('event-1'));

    final events = await dataSource.getEvents('owner-1');
    final operations = await dataSource.getDueOperations('owner-1');

    expect(events, hasLength(1));
    expect(events.single.title, 'Ôn tập Triết học');
    expect(events.single.isSynced, isFalse);
    expect(events.single.updatedAt, isNotNull);
    expect(operations, hasLength(1));
    expect(operations.single.operation, 'upsert');
    expect(operations.single.entityId, 'event-1');
  });

  test('coalesces repeated edits into the newest queued payload', () async {
    await dataSource.savePendingEvent('owner-1', _event('event-1'));
    await dataSource.savePendingEvent(
      'owner-1',
      _event('event-1').copyWith(title: 'Ôn tập Pháp luật'),
    );

    final events = await dataSource.getEvents('owner-1');
    final operations = await dataSource.getDueOperations('owner-1');

    expect(events.single.title, 'Ôn tập Pháp luật');
    expect(operations, hasLength(1));
    expect(
      dataSource.decodeEventPayload(operations.single.payloadJson!).title,
      'Ôn tập Pháp luật',
    );
  });

  test('keeps schedule records isolated by owner', () async {
    await dataSource.savePendingEvent('owner-1', _event('event-1'));

    expect(await dataSource.getEvents('owner-2'), isEmpty);
    expect(await dataSource.getEvents('owner-1'), hasLength(1));
  });

  test(
    'delete writes a tombstone operation after removing the local row',
    () async {
      await dataSource.savePendingEvent('owner-1', _event('event-1'));
      await dataSource.deletePendingEvent('owner-1', 'event-1');

      expect(await dataSource.getEvents('owner-1'), isEmpty);
      final operations = await dataSource.getDueOperations('owner-1');
      expect(operations, hasLength(1));
      expect(operations.single.operation, 'delete');
      expect(operations.single.payloadJson, isNull);
    },
  );

  test('merges remote rows and drops stale synced cache entries', () async {
    await dataSource.saveRemoteEvent('owner-1', _event('remote-event'));
    await dataSource.saveRemoteEvent('owner-1', _event('stale-event'));
    await dataSource.savePendingEvent('owner-1', _event('pending-event'));

    await dataSource.removeEventsMissingFromRemote('owner-1', {'remote-event'});

    expect(await dataSource.getEventById('owner-1', 'remote-event'), isNotNull);
    expect(await dataSource.getEventById('owner-1', 'stale-event'), isNull);
    expect(
      await dataSource.getEventById('owner-1', 'pending-event'),
      isNotNull,
    );
    expect(
      await dataSource.getOperation('owner-1', 'pending-event'),
      isNotNull,
    );
    expect(await dataSource.getOperation('owner-2', 'pending-event'), isNull);
  });

  test(
    'records failed sync attempts and removes resolved operations',
    () async {
      await dataSource.savePendingEvent('owner-1', _event('retry-event'));
      final operation = (await dataSource.getDueOperations('owner-1')).single;

      await dataSource.recordFailure(operation, StateError('offline'));
      final retried = await dataSource.getDueOperations('owner-1');
      final allOperations = await (database.select(
        database.pendingSyncOperations,
      )).get();
      expect(retried, isEmpty);
      expect(allOperations.single.attempts, 1);
      expect(allOperations.single.lastError, contains('offline'));
      expect(allOperations.single.nextAttemptAt, isNotNull);

      await dataSource.removeOperation(operation.id);
      expect(await dataSource.getDueOperations('owner-1'), isEmpty);
    },
  );
}

ScheduleEvent _event(String id) => ScheduleEvent(
  id: id,
  title: 'Ôn tập Triết học',
  subject: 'Triết học',
  type: ScheduleEventType.selfStudy,
  format: ScheduleEventFormat.selfStudy,
  startsAt: DateTime(2026, 11, 10, 10),
  endsAt: DateTime(2026, 11, 10, 12),
  location: '',
  note: '',
  repeat: 'Không lặp lại',
  reminder: 'Không nhắc trước',
  checklist: const [],
);
