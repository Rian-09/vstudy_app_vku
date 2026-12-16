import 'package:flutter_application_1/features/schedule/data/models/calendar_event.dart';
import 'package:flutter_application_1/features/schedule/domain/entities/schedule_change.dart';
import 'package:flutter_application_1/features/schedule/domain/entities/schedule_event.dart';
import 'package:flutter_application_1/features/schedule/domain/entities/schedule_occurrence_override.dart';
import 'package:flutter_application_1/features/schedule/domain/repositories/schedule_change_repository.dart';
import 'package:flutter_application_1/features/schedule/domain/repositories/schedule_repository.dart';
import 'package:flutter_application_1/features/schedule/domain/usecases/apply_schedule_change.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final occurrence = DateTime(2026, 12, 21);

  test('cancel changes only one occurrence of a weekly class', () async {
    final overrides = _Overrides();
    final schedule = _Schedule([_weeklyClass()]);
    await _apply(
      schedule,
      overrides,
    ).call(_change(ScheduleChangeType.cancel, originalDate: occurrence));
    expect(overrides.values.single.cancelled, isTrue);
    expect(overrides.values.single.occurrenceDate, occurrence);
    expect(schedule.events.single.repeat, 'Hằng tuần');
  });

  test(
    'makeup adds a one-time class without changing weekly template',
    () async {
      final schedule = _Schedule([_weeklyClass()]);
      await _apply(schedule, _Overrides()).call(
        _change(
          ScheduleChangeType.makeup,
          newDate: DateTime(2026, 12, 23),
          slot: '10:00-11:00',
          room: 'A204',
        ),
      );
      expect(schedule.events, hasLength(2));
      final makeup = schedule.events.last;
      expect(makeup.startsAt, DateTime(2026, 12, 23, 10));
      expect(makeup.location, 'A204');
      expect(makeup.repeat, 'Không lặp lại');
    },
  );

  test('room change is stored for one occurrence', () async {
    final overrides = _Overrides();
    await _apply(_Schedule([_weeklyClass()]), overrides).call(
      _change(
        ScheduleChangeType.roomChange,
        originalDate: occurrence,
        room: 'B305',
      ),
    );
    expect(overrides.values.single.room, 'B305');
    expect(overrides.values.single.occurrenceDate, occurrence);
  });

  test('time change is stored for one occurrence', () async {
    final overrides = _Overrides();
    await _apply(_Schedule([_weeklyClass()]), overrides).call(
      _change(
        ScheduleChangeType.timeChange,
        originalDate: occurrence,
        slot: '09:30-11:00',
      ),
    );
    expect(overrides.values.single.startMinute, 570);
    expect(overrides.values.single.endMinute, 660);
  });

  test('exam creates a one-time schedule item', () async {
    final schedule = _Schedule([_weeklyClass()]);
    await _apply(schedule, _Overrides()).call(
      _change(
        ScheduleChangeType.exam,
        newDate: DateTime(2026, 12, 26),
        slot: '13:00-15:00',
      ),
    );
    expect(schedule.events, hasLength(2));
    expect(schedule.events.last.title, 'Thi Lập trình di động');
    expect(schedule.events.last.startsAt, DateTime(2026, 12, 26, 13));
  });

  test('calendar expansion hides and modifies only overridden occurrence', () {
    final template = _calendarClass();
    final expanded = expandCalendarEventsForRange(
      [template],
      DateTime(2026, 12, 21),
      DateTime(2026, 12, 28),
      overrides: [
        ScheduleOccurrenceOverride(
          eventId: template.id,
          occurrenceDate: occurrence,
          cancelled: true,
        ),
        ScheduleOccurrenceOverride(
          eventId: template.id,
          occurrenceDate: DateTime(2026, 12, 28),
          room: 'C101',
        ),
      ],
    );
    expect(expanded, hasLength(1));
    expect(expanded.single.date, DateTime(2026, 12, 28));
    expect(expanded.single.location, 'C101');
  });
}

ApplyScheduleChange _apply(_Schedule schedule, _Overrides overrides) =>
    ApplyScheduleChange(
      scheduleRepository: schedule,
      overrideRepository: overrides,
    );

ScheduleChange _change(
  ScheduleChangeType type, {
  DateTime? originalDate,
  DateTime? newDate,
  String slot = '',
  String room = '',
}) => ScheduleChange(
  id: 'change-1',
  gmailMessageId: 'mail-1',
  type: type,
  subject: 'Lập trình di động',
  originalDate: originalDate,
  newDate: newDate,
  slot: slot,
  room: room,
  reason: '',
  confidence: 0.9,
  status: ScheduleChangeStatus.pending,
);

ScheduleEvent _weeklyClass() => ScheduleEvent(
  id: 'class-1',
  title: 'Lập trình di động',
  subject: 'Lập trình di động',
  type: ScheduleEventType.classSession,
  format: ScheduleEventFormat.inClass,
  startsAt: DateTime(2026, 12, 14, 8),
  endsAt: DateTime(2026, 12, 14, 10),
  location: 'A101',
  note: '',
  repeat: 'Hằng tuần',
  reminder: 'Không nhắc trước',
  checklist: const [],
);

CalendarEvent _calendarClass() => CalendarEvent(
  id: 'class-1',
  title: 'Lập trình di động',
  subject: 'Lập trình di động',
  type: CalendarEventType.classSession,
  format: CalendarEventFormat.inClass,
  date: DateTime(2026, 12, 14),
  startTime: const TimeOfDay(hour: 8, minute: 0),
  endTime: const TimeOfDay(hour: 10, minute: 0),
  location: 'A101',
  note: '',
  repeat: 'Hằng tuần',
  reminder: 'Không nhắc trước',
  checklist: const [],
);

class _Overrides implements ScheduleOccurrenceOverrideRepository {
  final values = <ScheduleOccurrenceOverride>[];
  @override
  Future<List<ScheduleOccurrenceOverride>> getAll() async => values;
  @override
  Future<void> save(ScheduleOccurrenceOverride override) async {
    values.add(override);
  }
}

class _Schedule implements ScheduleRepository {
  _Schedule(this.events);
  final List<ScheduleEvent> events;
  @override
  Future<void> addEvent(ScheduleEvent event) async {
    events.add(event);
  }

  @override
  Future<void> deleteEvent(String id) async {
    events.removeWhere((item) => item.id == id);
  }

  @override
  Future<ScheduleEvent?> getEventById(String id) async =>
      events.where((item) => item.id == id).firstOrNull;
  @override
  Future<List<ScheduleEvent>> getEvents() async => events;
  @override
  Future<void> updateEvent(ScheduleEvent event) async {}
  @override
  Future<void> updateStatus(String id, ScheduleEventStatus status) async {}
}
