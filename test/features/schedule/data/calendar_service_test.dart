import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/features/schedule/data/datasources/calendar_service.dart';
import 'package:flutter_application_1/features/schedule/data/models/calendar_event.dart';

void main() {
  test('filters and sorts events and supports add, update, and delete', () {
    final service = CalendarService.instance;
    final eventDate = DateTime(2026, 11, 16);
    final first = _event('calendar-test-first', eventDate, 9);
    final second = _event('calendar-test-second', eventDate, 8);
    final outsideRange = _event(
      'calendar-test-outside',
      DateTime(2026, 11, 17),
      8,
    );
    addTearDown(() {
      service.deleteEvent(first.id);
      service.deleteEvent(second.id);
      service.deleteEvent(outsideRange.id);
    });

    service.addEvent(first);
    service.addEvent(second);
    service.addEvent(outsideRange);

    expect(service.eventsForDate(eventDate).take(2).map((e) => e.id), [
      second.id,
      first.id,
    ]);
    expect(
      service.eventsInRange(eventDate, eventDate).map((e) => e.id),
      containsAll([first.id, second.id]),
    );
    expect(service.eventById(first.id), first);

    final updated = first.copyWith(title: 'Updated');
    service.updateEvent(updated);
    expect(service.eventById(first.id)?.title, 'Updated');
    service.updateEvent(_event('missing', eventDate, 10));
    service.deleteEvent(second.id);
    expect(service.eventById(second.id), isNull);
  });
}

CalendarEvent _event(String id, DateTime date, int hour) => CalendarEvent(
  id: id,
  title: id,
  subject: 'Triết học',
  type: CalendarEventType.deadline,
  format: CalendarEventFormat.free,
  date: date,
  startTime: TimeOfDay(hour: hour, minute: 0),
  endTime: TimeOfDay(hour: hour + 1, minute: 0),
  location: '',
  note: '',
  repeat: '',
  reminder: '',
  checklist: const [],
);
