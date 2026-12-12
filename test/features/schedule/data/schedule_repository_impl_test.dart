import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/features/schedule/data/datasources/schedule_datasource.dart';
import 'package:flutter_application_1/features/schedule/data/repositories/schedule_repository_impl.dart';
import 'package:flutter_application_1/features/schedule/domain/entities/schedule_event.dart';

class _FakeScheduleDataSource implements ScheduleDataSource {
  final Map<String, ScheduleEvent> events = {};

  @override
  Future<List<ScheduleEvent>> getEvents() async => events.values.toList();

  @override
  Future<ScheduleEvent?> getEventById(String id) async => events[id];

  @override
  Future<void> addEvent(ScheduleEvent event) async {
    events[event.id] = event;
  }

  @override
  Future<void> updateEvent(ScheduleEvent event) async {
    events[event.id] = event;
  }

  @override
  Future<void> deleteEvent(String id) async {
    events.remove(id);
  }

  @override
  Future<void> updateStatus(String id, ScheduleEventStatus status) async {
    final event = events[id];
    if (event != null) events[id] = event.copyWith(status: status);
  }
}

void main() {
  test('forwards schedule repository operations to its datasource', () async {
    final source = _FakeScheduleDataSource();
    final repository = ScheduleRepositoryImpl(source);

    await repository.addEvent(_event);
    expect((await repository.getEvents()).single.id, _event.id);
    expect((await repository.getEventById(_event.id))?.title, _event.title);

    await repository.updateStatus(_event.id, ScheduleEventStatus.done);
    expect(
      (await repository.getEventById(_event.id))?.status,
      ScheduleEventStatus.done,
    );
    await repository.updateEvent(_event.copyWith(title: 'Updated'));
    expect((await repository.getEventById(_event.id))?.title, 'Updated');
    await repository.deleteEvent(_event.id);
    expect(await repository.getEvents(), isEmpty);
  });
}

final _event = ScheduleEvent(
  id: 'repository-event',
  title: 'Review',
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
