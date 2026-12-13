import 'package:flutter_application_1/core/presentation/screens/home/home_data.dart';
import 'package:flutter_application_1/features/schedule/data/models/calendar_event.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

CalendarEvent _event(
  String id,
  DateTime start, {
  CalendarEventStatus status = CalendarEventStatus.todo,
}) => CalendarEvent(
  id: id,
  title: id,
  subject: '',
  type: CalendarEventType.deadline,
  format: CalendarEventFormat.free,
  date: DateTime(start.year, start.month, start.day),
  startTime: TimeOfDay(hour: start.hour, minute: start.minute),
  endTime: TimeOfDay(hour: start.hour + 1, minute: start.minute),
  location: '',
  note: '',
  repeat: '',
  reminder: '',
  checklist: const [],
  status: status,
);

void main() {
  test('orders future entries, caps at three, and excludes done/cancelled', () {
    final now = DateTime(2026, 12, 11, 8);
    final selected = selectHomeUpcomingEvents([
      _event('later', now.add(const Duration(hours: 4))),
      _event(
        'done',
        now.add(const Duration(hours: 1)),
        status: CalendarEventStatus.done,
      ),
      _event('past', now.subtract(const Duration(hours: 3))),
      _event('third', now.add(const Duration(hours: 3))),
      _event(
        'cancelled',
        now.add(const Duration(minutes: 30)),
        status: CalendarEventStatus.cancelled,
      ),
      _event('first', now.add(const Duration(hours: 1))),
      _event('second', now.add(const Duration(hours: 2))),
    ], now: now);

    expect(selected.map((event) => event.id), ['first', 'second', 'third']);
  });

  test('returns an empty list when no eligible entries exist', () {
    final now = DateTime(2026, 12, 11, 8);
    expect(
      selectHomeUpcomingEvents([
        _event(
          'done',
          now.add(const Duration(hours: 1)),
          status: CalendarEventStatus.done,
        ),
      ], now: now),
      isEmpty,
    );
  });
}
