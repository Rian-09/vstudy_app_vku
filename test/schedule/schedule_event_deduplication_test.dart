import 'package:flutter_application_1/features/schedule/domain/entities/schedule_event.dart';
import 'package:flutter_application_1/features/schedule/data/datasources/schedule_datasource.dart';
import 'package:flutter_application_1/features/schedule/data/repositories/schedule_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryScheduleDataSource implements ScheduleDataSource {
  _MemoryScheduleDataSource(this.events);

  final List<ScheduleEvent> events;

  @override
  Future<List<ScheduleEvent>> getEvents() async => events;

  @override
  Future<ScheduleEvent?> getEventById(String id) async {
    for (final event in events) {
      if (event.id == id) return event;
    }
    return null;
  }

  @override
  Future<void> addEvent(ScheduleEvent event) async => events.add(event);

  @override
  Future<void> updateEvent(ScheduleEvent event) async {}

  @override
  Future<void> deleteEvent(String id) async {}

  @override
  Future<void> updateStatus(String id, ScheduleEventStatus status) async {
    final index = events.indexWhere((event) => event.id == id);
    if (index >= 0) events[index] = events[index].copyWith(status: status);
  }
}

ScheduleEvent _classEvent({
  required String id,
  required String title,
  required DateTime startsAt,
  ScheduleEventStatus status = ScheduleEventStatus.todo,
}) => ScheduleEvent(
  id: id,
  title: title,
  subject: 'Giải tích 1',
  type: ScheduleEventType.classSession,
  format: ScheduleEventFormat.inClass,
  startsAt: startsAt,
  endsAt: startsAt.add(const Duration(hours: 3)),
  location: 'A101',
  note: '',
  repeat: 'Hằng tuần',
  reminder: '',
  checklist: const [],
  status: status,
);

void main() {
  test('deduplicates identical schedule rows but keeps different sessions', () {
    final startsAt = DateTime(2026, 12, 14, 13);
    final events = deduplicateScheduleEvents([
      _classEvent(
        id: 'class-1',
        title: 'Phát triển ứng dụng di động',
        startsAt: startsAt,
      ),
      _classEvent(
        id: 'class-2',
        title: 'Phát triển ứng dụng di động',
        startsAt: startsAt,
      ),
      _classEvent(
        id: 'class-3',
        title: 'Phát triển ứng dụng di động',
        startsAt: startsAt.add(const Duration(days: 7)),
      ),
    ]);

    expect(events, hasLength(2));
    expect(events.map((event) => event.id), ['class-1', 'class-3']);
  });

  test('keeps an active duplicate visible when statuses are mixed', () {
    final startsAt = DateTime(2026, 12, 14, 13);
    final events = deduplicateScheduleEvents([
      _classEvent(id: 'class-open', title: 'Giải tích 1', startsAt: startsAt),
      _classEvent(
        id: 'class-done',
        title: 'Giải tích 1',
        startsAt: startsAt,
        status: ScheduleEventStatus.done,
      ),
    ]);

    expect(events, hasLength(1));
    expect(events.single.status, ScheduleEventStatus.todo);
  });

  test(
    'status changes apply to all copies of the same schedule event',
    () async {
      final startsAt = DateTime(2026, 12, 14, 13);
      final source = _MemoryScheduleDataSource([
        _classEvent(id: 'class-1', title: 'Giải tích 1', startsAt: startsAt),
        _classEvent(id: 'class-2', title: 'Giải tích 1', startsAt: startsAt),
      ]);

      await ScheduleRepositoryImpl(source)
          .updateStatus('class-1', ScheduleEventStatus.done);

      expect(
        source.events.map((event) => event.status),
        everyElement(ScheduleEventStatus.done),
      );
    },
  );
}
