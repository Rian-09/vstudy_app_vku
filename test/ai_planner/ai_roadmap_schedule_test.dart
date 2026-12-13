import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/features/ai_planner/data/datasources/ai_service.dart';
import 'package:flutter_application_1/features/schedule/domain/entities/schedule_event.dart';

ScheduleEvent _event({
  required String id,
  required ScheduleEventType type,
  required String subject,
  ScheduleEventStatus status = ScheduleEventStatus.todo,
}) => ScheduleEvent(
  id: id,
  title: subject,
  subject: subject,
  type: type,
  format: type == ScheduleEventType.classSession
      ? ScheduleEventFormat.inClass
      : ScheduleEventFormat.free,
  startsAt: DateTime(2099, 1, 5, 9),
  endsAt: DateTime(2099, 1, 5, 10),
  location: 'A101',
  note: '',
  repeat: 'Không lặp lại',
  reminder: '',
  checklist: const [],
  status: status,
);

void main() {
  test('roadmap tasks use only supplied confirmed class events', () {
    final tasks = AiService.roadmapTasksForSchedule([
      _event(
        id: 'class-1',
        type: ScheduleEventType.classSession,
        subject: 'Giải tích',
      ),
      _event(
        id: 'deadline-1',
        type: ScheduleEventType.deadline,
        subject: 'Nộp báo cáo',
      ),
    ], from: DateTime(2099, 1, 1));

    expect(tasks, hasLength(1));
    expect(tasks.single.title, 'Giải tích');
    expect(tasks.single.subtitle, contains('A101'));
  });

  test('draft values are not accepted as roadmap inputs', () {
    final tasks = AiService.roadmapTasksForSchedule(
      const <ScheduleEvent>[],
      from: DateTime(2099, 1, 1),
    );

    expect(tasks, isEmpty);
  });

  test(
    'roadmap class list collapses duplicates but keeps an active event visible',
    () {
      final duplicate = _event(
        id: 'class-duplicate',
        type: ScheduleEventType.classSession,
        subject: 'Giải tích',
      );
      final completedDuplicate = _event(
        id: 'class-completed',
        type: ScheduleEventType.classSession,
        subject: 'Giải tích',
        status: ScheduleEventStatus.done,
      );
      final otherClass = _event(
        id: 'class-other',
        type: ScheduleEventType.classSession,
        subject: 'Lập trình mạng',
      );

      final classes = AiService.confirmedClassesForRoadmap([
        duplicate,
        completedDuplicate,
        otherClass,
      ], from: DateTime(2099, 1, 1));
      final tasks = AiService.roadmapTasksForSchedule(
        classes,
        from: DateTime(2099, 1, 1),
      );

      expect(classes, hasLength(2));
      expect(tasks, hasLength(2));
      expect(tasks.first.title, 'Giải tích');
      expect(tasks.first.done, isFalse);
    },
  );
}
