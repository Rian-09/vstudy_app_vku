import 'package:flutter_application_1/features/schedule/domain/entities/schedule_event.dart';
import 'package:flutter_application_1/features/schedule/domain/services/answer_composer.dart';
import 'package:flutter_application_1/features/schedule/domain/services/intent_parser.dart';
import 'package:flutter_test/flutter_test.dart';

ScheduleEvent _event({
  required String id,
  required String title,
  required ScheduleEventType type,
  required DateTime start,
  String subject = '',
  String location = '',
  ScheduleEventStatus status = ScheduleEventStatus.todo,
}) => ScheduleEvent(
  id: id,
  title: title,
  subject: subject,
  type: type,
  format: ScheduleEventFormat.inClass,
  startsAt: start,
  endsAt: start.add(const Duration(hours: 1)),
  location: location,
  note: '',
  repeat: 'Không lặp lại',
  reminder: 'Không nhắc trước',
  checklist: const [],
  status: status,
);

void main() {
  const composer = AnswerComposer();
  final tomorrow = DateTime(2026, 12, 17);
  final events = [
    _event(
      id: 'c1',
      title: 'Lập trình',
      subject: 'Lập trình',
      type: ScheduleEventType.classSession,
      start: DateTime(2026, 12, 17, 7, 30),
      location: 'A101',
    ),
    _event(
      id: 'c2',
      title: 'Mạng máy tính',
      type: ScheduleEventType.classSession,
      start: DateTime(2026, 12, 17, 9),
      status: ScheduleEventStatus.cancelled,
    ),
    _event(
      id: 'd1',
      title: 'Nộp báo cáo',
      type: ScheduleEventType.deadline,
      start: DateTime(2026, 12, 17, 23, 59),
    ),
    _event(
      id: 'other',
      title: 'Không liên quan',
      type: ScheduleEventType.deadline,
      start: DateTime(2026, 12, 18),
    ),
  ];

  test('composes class and deadline answers from repository events', () {
    final answer = composer.compose(
      type: VoiceQuestionType.both,
      date: tomorrow,
      events: events,
    );
    expect(answer, contains('07:30 Lập trình, phòng A101'));
    expect(answer, contains('09:00 Mạng máy tính (tiết này đã nghỉ)'));
    expect(answer, contains('Nộp báo cáo'));
    expect(answer, isNot(contains('Không liên quan')));
  });

  test('reports empty schedule and deadlines clearly', () {
    final answer = composer.compose(
      type: VoiceQuestionType.both,
      date: DateTime(2026, 12, 19),
      events: events,
    );
    expect(answer, contains('Bạn không có tiết học nào'));
    expect(answer, contains('Bạn không có deadline nào'));
  });

  test('unknown intent produces clarification', () {
    expect(
      composer.compose(
        type: VoiceQuestionType.unknown,
        date: tomorrow,
        events: events,
      ),
      'Mình chưa hiểu bạn muốn hỏi về lịch học hay deadline.',
    );
  });
}
