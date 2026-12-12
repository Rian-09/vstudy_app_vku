import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:flutter_application_1/core/database/app_database.dart';
import 'package:flutter_application_1/features/schedule/data/datasources/offline_first_schedule_datasource.dart';
import 'package:flutter_application_1/features/schedule/data/datasources/schedule_datasource.dart';
import 'package:flutter_application_1/features/schedule/data/datasources/schedule_local_datasource.dart';
import 'package:flutter_application_1/features/schedule/domain/entities/schedule_event.dart';

class _MockConnectivity extends Mock implements Connectivity {}

class _MockRemoteScheduleDataSource extends Mock
    implements SupabaseScheduleDataSource {}

class _FakeScheduleEvent extends Fake implements ScheduleEvent {}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeScheduleEvent());
  });

  late AppDatabase database;
  late _MockConnectivity connectivity;
  late _MockRemoteScheduleDataSource remote;
  late OfflineFirstScheduleDataSource dataSource;
  bool? networkStatus;
  String? syncError;

  setUp(() {
    database = AppDatabase(executor: NativeDatabase.memory());
    connectivity = _MockConnectivity();
    remote = _MockRemoteScheduleDataSource();
    when(() => connectivity.onConnectivityChanged)
        .thenAnswer((_) => const Stream<List<ConnectivityResult>>.empty());
    when(() => remote.ownerId).thenReturn('owner-1');
    dataSource = OfflineFirstScheduleDataSource(
      localDataSource: ScheduleLocalDataSource(database),
      remoteDataSource: remote,
      connectivity: connectivity,
      onNetworkStatusChanged: (value) => networkStatus = value,
      onSyncErrorChanged: (value) => syncError = value,
    );
  });

  tearDown(() async {
    dataSource.dispose();
    await database.close();
  });

  test(
    'keeps new events local while offline and uploads them when online',
    () async {
      when(() => connectivity.checkConnectivity())
          .thenAnswer((_) async => [ConnectivityResult.none]);
      await dataSource.addEvent(_event);

      final offlineEvents = await dataSource.getEvents();
      expect(offlineEvents.single.isSynced, isFalse);
      expect(networkStatus, isFalse);

      when(() => connectivity.checkConnectivity())
          .thenAnswer((_) async => [ConnectivityResult.wifi]);
      var remotelySaved = false;
      when(() => remote.getEvents())
          .thenAnswer((_) async => remotelySaved ? [_event] : []);
      when(() => remote.getEventById(_event.id)).thenAnswer(
        (_) async => remotelySaved ? _event.copyWith(isSynced: true) : null,
      );
      when(() => remote.addEvent(any())).thenAnswer((invocation) async {
        remotelySaved = true;
      });

      await dataSource.syncPending();

      final syncedEvents = await dataSource.getEvents();
      expect(syncedEvents.single.isSynced, isTrue);
      expect(networkStatus, isTrue);
      expect(syncError, isNull);
      expect(
        await ScheduleLocalDataSource(database).getDueOperations('owner-1'),
        isEmpty,
      );
    },
  );

  test(
    'retains failed uploads locally and reports a retryable sync error',
    () async {
      when(() => connectivity.checkConnectivity())
          .thenAnswer((_) async => [ConnectivityResult.wifi]);
      when(() => remote.getEvents()).thenAnswer((_) async => []);
      when(() => remote.getEventById(_event.id)).thenAnswer((_) async => null);
      when(() => remote.addEvent(any()))
          .thenThrow(Exception('remote unavailable'));

      await dataSource.addEvent(_event);

      expect(syncError, contains('remote unavailable'));
      expect((await dataSource.getEvents()).single.isSynced, isFalse);
      final operations = await ScheduleLocalDataSource(database)
          .getDueOperations('owner-1');
      expect(operations, isEmpty);
      final queued = await (database.select(database.pendingSyncOperations))
          .get();
      expect(queued.single.attempts, 1);
      expect(queued.single.lastError, contains('remote unavailable'));
    },
  );

  test(
    'uses the newer remote event and removes its pending local edit',
    () async {
      when(() => connectivity.checkConnectivity())
          .thenAnswer((_) async => [ConnectivityResult.none]);
      await dataSource.addEvent(_event);

      final remoteVersion = _event.copyWith(
        title: 'Remote edit',
        updatedAt: DateTime.utc(2027, 1, 1),
        isSynced: true,
      );
      when(() => connectivity.checkConnectivity())
          .thenAnswer((_) async => [ConnectivityResult.wifi]);
      when(() => remote.getEvents()).thenAnswer((_) async => [remoteVersion]);

      await dataSource.syncPending();

      expect((await dataSource.getEvents()).single.title, 'Remote edit');
      expect(
        await ScheduleLocalDataSource(database).getDueOperations('owner-1'),
        isEmpty,
      );
    },
  );

  test(
    'deletes an event locally and queues a tombstone while offline',
    () async {
      when(() => connectivity.checkConnectivity())
          .thenAnswer((_) async => [ConnectivityResult.none]);
      await dataSource.addEvent(_event);

      await dataSource.deleteEvent(_event.id);

      expect(await dataSource.getEvents(), isEmpty);
      final rows = await (database.select(database.pendingSyncOperations))
          .get();
      expect(rows.single.operation, 'delete');
      expect(rows.single.entityId, _event.id);
    },
  );
}

final _event = ScheduleEvent(
  id: 'offline-event',
  title: 'Nộp bài',
  subject: 'Triết học',
  type: ScheduleEventType.deadline,
  format: ScheduleEventFormat.free,
  startsAt: DateTime(2026, 11, 12, 9),
  endsAt: DateTime(2026, 11, 12, 10),
  location: '',
  note: '',
  repeat: '',
  reminder: '',
  checklist: const [],
);
