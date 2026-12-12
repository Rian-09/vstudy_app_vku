import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/features/schedule/data/datasources/calendar_service.dart';
import 'package:flutter_application_1/features/schedule/data/datasources/schedule_datasource.dart';
import 'package:flutter_application_1/features/schedule/domain/entities/schedule_event.dart';

void main() {
  final service = CalendarService.instance;
  final dataSource = LocalScheduleDataSource(service);

  test(
    'local datasource converts and delegates schedule CRUD and status',
    () async {
      final event = _event();
      addTearDown(() => service.deleteEvent(event.id));

      await dataSource.addEvent(event);

      final events = await dataSource.getEvents();
      expect(events.any((item) => item.id == event.id), isTrue);
      expect((await dataSource.getEventById(event.id))?.title, event.title);
      expect(await dataSource.getEventById('missing-local-event'), isNull);

      final updated = event.copyWith(title: 'Updated deadline');
      await dataSource.updateEvent(updated);
      await dataSource.updateStatus(event.id, ScheduleEventStatus.inProgress);
      expect(
        (await dataSource.getEventById(event.id))?.title,
        'Updated deadline',
      );
      expect(
        (await dataSource.getEventById(event.id))?.status,
        ScheduleEventStatus.inProgress,
      );

      await dataSource.updateStatus(
        'missing-local-event',
        ScheduleEventStatus.done,
      );
      await dataSource.deleteEvent(event.id);
      expect(await dataSource.getEventById(event.id), isNull);
    },
  );
}

ScheduleEvent _event() {
  final startsAt = DateTime(2026, 11, 12, 9);
  return ScheduleEvent(
    id: 'local-datasource-test-event',
    title: 'Local datasource test',
    subject: 'Triết học',
    type: ScheduleEventType.deadline,
    format: ScheduleEventFormat.free,
    startsAt: startsAt,
    endsAt: startsAt.add(const Duration(hours: 1)),
    location: '',
    note: '',
    repeat: '',
    reminder: '',
    checklist: const [],
  );
}
