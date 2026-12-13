import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_application_1/features/ai_planner/domain/entities/ocr_schedule_draft.dart';
import 'package:flutter_application_1/features/schedule/domain/entities/schedule_event.dart';
import 'package:flutter_application_1/features/schedule/domain/repositories/schedule_repository.dart';
import 'package:flutter_application_1/features/schedule/domain/usecases/schedule_usecases.dart';
import 'package:flutter_application_1/features/schedule/data/datasources/offline_schedule_datasource.dart';
import 'package:flutter_application_1/features/schedule/data/local/schedule_database.dart';

class _RecordingScheduleRepository implements ScheduleRepository {
  final events = <ScheduleEvent>[];
  @override
  Future<void> addEvent(ScheduleEvent event) async => events.add(event);
  @override
  Future<void> deleteEvent(String id) async {}
  @override
  Future<ScheduleEvent?> getEventById(String id) async => null;
  @override
  Future<List<ScheduleEvent>> getEvents() async => events;
  @override
  Future<void> updateEvent(ScheduleEvent event) async {}
  @override
  Future<void> updateStatus(String id, ScheduleEventStatus status) async {}
}

void main() {
  test(
    'confirmed draft maps periods and repeat choice through repository',
    () async {
      final repository = _RecordingScheduleRepository();
      const draft = WeeklyScheduleDraft(
        entries: [
          ScheduleEntryDraft(
            weekday: 1,
            periods: [1, 2],
            subject: 'Giải tích',
            location: 'A101',
            repeat: ClassRepeatChoice.weekly,
          ),
        ],
      );

      final persisted = await ConfirmTimetableScheduleUseCase(repository)(
        draft,
        today: DateTime(2026, 12, 2), // Wednesday
      );

      expect(repository.events, hasLength(1));
      expect(persisted.single.startsAt, DateTime(2026, 12, 7, 7, 30));
      expect(persisted.single.endsAt, DateTime(2026, 12, 7, 9, 30));
      expect(persisted.single.subject, 'Giải tích');
      expect(persisted.single.location, 'A101');
      expect(persisted.single.repeat, 'Hằng tuần');
      expect(persisted.single.type, ScheduleEventType.classSession);
    },
  );

  test('no-repeat choice remains a one-time repository event', () async {
    final repository = _RecordingScheduleRepository();
    const draft = WeeklyScheduleDraft(
      entries: [
        ScheduleEntryDraft(weekday: 7, periods: [10], subject: 'Mạng máy tính'),
      ],
    );

    final persisted = await ConfirmTimetableScheduleUseCase(repository)(
      draft,
      today: DateTime(2026, 12, 2),
    );

    expect(persisted.single.startsAt, DateTime(2026, 12, 6, 17));
    expect(persisted.single.repeat, 'Không lặp lại');
  });

  test(
    'confirmation skips a class that already exists in the schedule',
    () async {
      final repository = _RecordingScheduleRepository();
      repository.events.add(
        ScheduleEvent(
          id: 'existing-calculus',
          title: 'Giải tích',
          subject: 'Giải tích',
          type: ScheduleEventType.classSession,
          format: ScheduleEventFormat.inClass,
          startsAt: DateTime(2026, 12, 7, 7, 30),
          endsAt: DateTime(2026, 12, 7, 8, 30),
          location: 'A101',
          note: '',
          repeat: 'Hằng tuần',
          reminder: '',
          checklist: const [],
        ),
      );
      const draft = WeeklyScheduleDraft(
        entries: [
          ScheduleEntryDraft(weekday: 1, periods: [1], subject: 'GIAI TICH'),
        ],
      );

      final saved = await ConfirmTimetableScheduleUseCase(repository)(
        draft,
        today: DateTime(2026, 12, 2),
      );

      expect(saved, isEmpty);
      expect(repository.events, hasLength(1));
    },
  );

  test(
    'native repository datasource stores confirmed events and queues sync',
    () async {
      final database = ScheduleDatabase(NativeDatabase.memory());
      final datasource = OfflineScheduleDataSource(
        database: database,
        client: SupabaseClient('http://127.0.0.1:54321', 'test-anon-key'),
      );
      final event = ScheduleEvent(
        id: 'confirmed-class',
        title: 'Cơ sở dữ liệu',
        subject: 'Cơ sở dữ liệu',
        type: ScheduleEventType.classSession,
        format: ScheduleEventFormat.inClass,
        startsAt: DateTime(2026, 12, 7, 7, 30),
        endsAt: DateTime(2026, 12, 7, 8, 30),
        location: 'A101',
        note: '',
        repeat: 'Hằng tuần',
        reminder: 'Không nhắc trước',
        checklist: const [],
      );

      await datasource.addEvent(event);

      expect((await database.getEvents()).single.id, event.id);
      final operation = (await database.pendingOperations()).single;
      expect(operation.entityId, event.id);
      expect(operation.operation, 'upsert');
      expect(jsonDecode(operation.payload)['repeat'], 'Hằng tuần');
      await datasource.dispose();
      await database.close();
    },
  );

  test('conflict checker normalizes subjects and distinguishes duplicates from overlaps', () {
    const draft = WeeklyScheduleDraft(
      entries: [
        ScheduleEntryDraft(weekday: 1, periods: [1], subject: 'Giải tích'),
      ],
    );
    final saved = ScheduleEvent(
      id: 'existing',
      title: 'GIAI TICH',
      subject: 'GIAI TICH',
      type: ScheduleEventType.classSession,
      format: ScheduleEventFormat.inClass,
      startsAt: DateTime(2026, 12, 7, 7, 30),
      endsAt: DateTime(2026, 12, 7, 8, 30),
      location: '',
      note: '',
      repeat: 'Hằng tuần',
      reminder: '',
      checklist: const [],
    );

    final conflicts = const CompareScheduleDraftUseCase()(draft, [
      saved,
    ], today: DateTime(2026, 12, 2));

    expect(conflicts, hasLength(1));
    expect(conflicts.single.kind, ScheduleConflictKind.duplicate);
    expect(conflicts.single.eventId, 'existing');
  });
}
