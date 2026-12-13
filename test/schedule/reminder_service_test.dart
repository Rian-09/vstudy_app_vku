import 'package:flutter_application_1/features/schedule/data/datasources/reminder_service.dart';
import 'package:flutter_application_1/features/schedule/domain/entities/schedule_event.dart';
import 'package:flutter_test/flutter_test.dart';

ScheduleEvent _event(ScheduleEventType type) {
  final startsAt = DateTime(2026, 12, 14, 14);
  return ScheduleEvent(
    id: 'event-id',
    title: 'Ôn tập',
    subject: 'Giải tích',
    type: type,
    format: ScheduleEventFormat.selfStudy,
    startsAt: startsAt,
    endsAt: startsAt.add(const Duration(hours: 1)),
    location: '',
    note: '',
    repeat: 'Không lặp lại',
    reminder: 'Trước 1 tiếng',
    checklist: const [],
  );
}

void main() {
  test('study reminders are anchored before the session starts', () {
    final event = _event(ScheduleEventType.selfStudy);

    expect(
      reminderTimeForEvent(event, const Duration(hours: 1)),
      DateTime(2026, 12, 14, 13),
    );
  });

  test('deadline reminders remain anchored before the due time', () {
    final event = _event(ScheduleEventType.deadline);

    expect(
      reminderTimeForEvent(event, const Duration(hours: 1)),
      DateTime(2026, 12, 14, 14),
    );
  });
}
