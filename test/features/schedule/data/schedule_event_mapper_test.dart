import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/features/schedule/data/models/calendar_event.dart';
import 'package:flutter_application_1/features/schedule/data/models/schedule_event_mapper.dart';
import 'package:flutter_application_1/features/schedule/domain/entities/schedule_event.dart';

void main() {
  test('calendar model derives duration, labels, and copy values', () {
    final calendar = CalendarEvent(
      id: 'calendar-1',
      title: 'Review',
      subject: 'Law',
      type: CalendarEventType.selfStudy,
      format: CalendarEventFormat.online,
      date: DateTime(2026, 11, 12),
      startTime: const TimeOfDay(hour: 9, minute: 30),
      endTime: const TimeOfDay(hour: 11, minute: 0),
      location: 'Online',
      note: '',
      repeat: '',
      reminder: '',
      checklist: const [],
    );

    expect(calendar.duration, const Duration(minutes: 90));
    expect(calendar.type.label, 'Tự học');
    expect(calendar.format.label, 'Trực tuyến');
    expect(formatCalendarTime(calendar.startTime), '09:30');
    expect(calendar.copyWith(title: 'Updated').title, 'Updated');
  });

  test('maps schedule entities to calendar models and back', () {
    final startsAt = DateTime(2026, 11, 12, 9, 15);
    final event = ScheduleEvent(
      id: 'event-1',
      title: 'Nộp bài',
      subject: 'Triết học',
      type: ScheduleEventType.deadline,
      format: ScheduleEventFormat.free,
      startsAt: startsAt,
      endsAt: startsAt.add(const Duration(hours: 1)),
      location: 'Online',
      note: 'Hoàn thành báo cáo',
      repeat: 'Không lặp lại',
      reminder: 'Trước 1 tiếng',
      checklist: const ['Kiểm tra file'],
      status: ScheduleEventStatus.inProgress,
      updatedAt: DateTime.utc(2026, 11, 10),
      isSynced: false,
    );

    final calendar = event.toModel();
    final restored = calendar.toEntity();

    expect(calendar.date, DateTime(2026, 11, 12));
    expect(calendar.startTime, const TimeOfDay(hour: 9, minute: 15));
    expect(calendar.type, CalendarEventType.deadline);
    expect(restored.id, event.id);
    expect(restored.startsAt, event.startsAt);
    expect(restored.status, ScheduleEventStatus.inProgress);
    expect(restored.isSynced, isFalse);
    expect(restored.checklist, event.checklist);
  });
}
