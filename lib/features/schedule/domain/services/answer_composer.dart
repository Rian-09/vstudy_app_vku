import '../entities/schedule_event.dart';
import 'intent_parser.dart';

class AnswerComposer {
  const AnswerComposer();

  String compose({
    required VoiceQuestionType type,
    required DateTime date,
    required List<ScheduleEvent> events,
  }) {
    final sameDay = events.where(
      (event) =>
          event.startsAt.year == date.year &&
          event.startsAt.month == date.month &&
          event.startsAt.day == date.day,
    );
    final classes =
        sameDay
            .where((event) => event.type == ScheduleEventType.classSession)
            .toList()
          ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final deadlines =
        sameDay
            .where((event) => event.type == ScheduleEventType.deadline)
            .toList()
          ..sort((a, b) => a.endsAt.compareTo(b.endsAt));
    final parts = <String>[];
    if (type == VoiceQuestionType.schedule || type == VoiceQuestionType.both) {
      if (classes.isEmpty) {
        parts.add('Bạn không có tiết học nào vào ${_date(date)}.');
      } else {
        parts.add(
          'Các tiết học ${_date(date)}: ${classes.map(_classLabel).join('; ')}.',
        );
      }
    }
    if (type == VoiceQuestionType.deadline || type == VoiceQuestionType.both) {
      if (deadlines.isEmpty) {
        parts.add('Bạn không có deadline nào vào ${_date(date)}.');
      } else {
        parts.add(
          'Deadline ${_date(date)}: ${deadlines.map((event) => event.title).join('; ')}.',
        );
      }
    }
    if (parts.isEmpty) {
      return 'Mình chưa hiểu bạn muốn hỏi về lịch học hay deadline.';
    }
    return parts.join(' ');
  }

  String _classLabel(ScheduleEvent event) {
    final time =
        '${event.startsAt.hour.toString().padLeft(2, '0')}:${event.startsAt.minute.toString().padLeft(2, '0')}';
    if (event.status == ScheduleEventStatus.cancelled) {
      return '$time ${event.subject.isEmpty ? event.title : event.subject} (tiết này đã nghỉ)';
    }
    return '$time ${event.subject.isEmpty ? event.title : event.subject}'
        '${event.location.isEmpty ? '' : ', phòng ${event.location}'}';
  }

  String _date(DateTime date) => '${date.day}/${date.month}';
}
