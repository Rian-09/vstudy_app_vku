import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/features/schedule/domain/entities/schedule_event.dart';
import 'package:flutter_application_1/features/schedule/domain/usecases/filter_schedule_events_usecase.dart';

void main() {
  const filterEvents = FilterScheduleEventsUseCase();

  test('orders urgent upcoming events before later and completed events', () {
    final now = DateTime.now();
    final events = [
      _event(
        'future',
        startsAt: now.add(const Duration(days: 10)),
        endsAt: now.add(const Duration(days: 10, hours: 1)),
      ),
      _event(
        'done',
        startsAt: now.add(const Duration(hours: 1)),
        endsAt: now.add(const Duration(hours: 2)),
        status: ScheduleEventStatus.done,
      ),
      _event(
        'soon',
        startsAt: now.add(const Duration(days: 4)),
        endsAt: now.add(const Duration(days: 4, hours: 1)),
      ),
      _event(
        'urgent',
        startsAt: now.add(const Duration(hours: 1)),
        endsAt: now.add(const Duration(hours: 2)),
      ),
    ];

    final result = filterEvents(events, const ScheduleEventFilter());

    expect(result.map((event) => event.id), [
      'urgent',
      'soon',
      'future',
      'done',
    ]);
  });

  test('filters by subject, status, and inclusive date range', () {
    final events = [
      _event(
        'first',
        subject: 'Triết học',
        startsAt: DateTime(2026, 11, 10, 9),
        endsAt: DateTime(2026, 11, 10, 10),
      ),
      _event(
        'last',
        subject: 'Triết học',
        startsAt: DateTime(2026, 11, 12, 9),
        endsAt: DateTime(2026, 11, 12, 10),
        status: ScheduleEventStatus.inProgress,
      ),
      _event(
        'other-subject',
        subject: 'Pháp luật',
        startsAt: DateTime(2026, 11, 11, 9),
        endsAt: DateTime(2026, 11, 11, 10),
        status: ScheduleEventStatus.inProgress,
      ),
    ];

    final result = filterEvents(
      events,
      ScheduleEventFilter(
        subject: 'Triết học',
        status: ScheduleEventStatus.inProgress,
        from: DateTime(2026, 11, 10),
        to: DateTime(2026, 11, 12),
      ),
    );

    expect(result.map((event) => event.id), ['last']);
  });
}

ScheduleEvent _event(
  String id, {
  String subject = 'Triết học',
  required DateTime startsAt,
  required DateTime endsAt,
  ScheduleEventStatus status = ScheduleEventStatus.todo,
}) => ScheduleEvent(
  id: id,
  title: id,
  subject: subject,
  type: ScheduleEventType.deadline,
  format: ScheduleEventFormat.free,
  startsAt: startsAt,
  endsAt: endsAt,
  location: '',
  note: '',
  repeat: '',
  reminder: '',
  checklist: const [],
  status: status,
);
