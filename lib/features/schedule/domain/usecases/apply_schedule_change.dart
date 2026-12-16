import '../entities/schedule_change.dart';
import '../entities/schedule_event.dart';
import '../entities/schedule_occurrence_override.dart';
import '../repositories/schedule_change_repository.dart';
import '../repositories/schedule_repository.dart';
import '../../data/models/schedule_event_id.dart';

class ApplyScheduleChange {
  const ApplyScheduleChange({
    required ScheduleRepository scheduleRepository,
    required ScheduleOccurrenceOverrideRepository overrideRepository,
  }) : _schedule = scheduleRepository,
       _overrides = overrideRepository;

  final ScheduleRepository _schedule;
  final ScheduleOccurrenceOverrideRepository _overrides;

  Future<void> call(ScheduleChange change) async {
    final events = await _schedule.getEvents();
    final occurrenceDate = change.originalDate ?? change.newDate;
    final template = _findClass(events, change.subject, occurrenceDate);

    switch (change.type) {
      case ScheduleChangeType.cancel:
        if (template == null || occurrenceDate == null) {
          throw StateError('Không tìm thấy buổi học cần hủy trong lịch.');
        }
        await _overrides.save(ScheduleOccurrenceOverride(
          eventId: template.id,
          occurrenceDate: occurrenceDate,
          cancelled: true,
        ));
      case ScheduleChangeType.makeup:
      case ScheduleChangeType.exam:
        final date = change.newDate ?? occurrenceDate;
        if (date == null) throw StateError('Thông báo chưa có ngày học cụ thể.');
        final startEnd = _parseSlot(change.slot) ?? _templateMinutes(template);
        final start = startEnd.$1;
        final end = startEnd.$2;
        final isExam = change.type == ScheduleChangeType.exam;
        await _schedule.addEvent(ScheduleEvent(
          id: newScheduleEventId(),
          title: isExam ? 'Thi ${change.subject}'.trim() : change.subject,
          subject: change.subject,
          type: ScheduleEventType.classSession,
          format: template?.format ?? ScheduleEventFormat.inClass,
          startsAt: DateTime(date.year, date.month, date.day, start ~/ 60, start % 60),
          endsAt: DateTime(date.year, date.month, date.day, end ~/ 60, end % 60),
          location: change.room.isNotEmpty ? change.room : template?.location ?? '',
          note: change.reason,
          repeat: 'Không lặp lại',
          reminder: 'Không nhắc trước',
          checklist: const [],
        ));
      case ScheduleChangeType.roomChange:
      case ScheduleChangeType.timeChange:
        if (template == null || occurrenceDate == null) {
          throw StateError('Không tìm thấy buổi học cần cập nhật trong lịch.');
        }
        final range = _parseSlot(change.slot);
        final movedToDate = change.type == ScheduleChangeType.timeChange
            ? change.newDate
            : null;
        await _overrides.save(ScheduleOccurrenceOverride(
          eventId: template.id,
          occurrenceDate: occurrenceDate,
          movedToDate: movedToDate,
          startMinute: range?.$1,
          endMinute: range?.$2,
          room: change.room.isEmpty ? null : change.room,
        ));
      case ScheduleChangeType.other:
        throw UnsupportedError('Thông báo này chưa có thay đổi lịch để áp dụng.');
    }
  }

  ScheduleEvent? _findClass(
    List<ScheduleEvent> events,
    String subject,
    DateTime? date,
  ) {
    if (date == null) return null;
    for (final event in events) {
      if (event.type != ScheduleEventType.classSession ||
          _normalize(event.subject) != _normalize(subject)) {
        continue;
      }
      final weekly = event.repeat.toLowerCase().contains('tuần') ||
          event.repeat.toLowerCase().contains('weekly');
      final matchesDate = weekly
          ? event.startsAt.weekday == date.weekday &&
                !_dateOnly(date).isBefore(_dateOnly(event.startsAt))
          : _dateOnly(date) == _dateOnly(event.startsAt);
      if (matchesDate) return event;
    }
    return null;
  }

  (int, int)? _parseSlot(String value) {
    final match = RegExp(
      r'(\d{1,2}):(\d{2})\s*(?:-|–|đến)\s*(\d{1,2}):(\d{2})',
      caseSensitive: false,
    ).firstMatch(value);
    if (match == null) return null;
    final start = int.parse(match.group(1)!) * 60 + int.parse(match.group(2)!);
    final end = int.parse(match.group(3)!) * 60 + int.parse(match.group(4)!);
    return start < end ? (start, end) : null;
  }

  (int, int) _templateMinutes(ScheduleEvent? template) => template == null
      ? (8 * 60, 9 * 60)
      : (
          template.startsAt.hour * 60 + template.startsAt.minute,
          template.endsAt.hour * 60 + template.endsAt.minute,
        );

  DateTime _dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);

  String _normalize(String value) {
    var result = value.trim().toLowerCase();
    const accented = 'áàảãạăắằẳẵặâấầẩẫậéèẻẽẹêếềểễệíìỉĩịóòỏõọôốồổỗộơớờởỡợúùủũụưứừửữựýỳỷỹỵđ';
    const plain = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
    for (var index = 0; index < accented.length; index++) {
      result = result.replaceAll(accented[index], plain[index]);
    }
    return result.replaceAll(RegExp(r'[^a-z0-9]+'), '');
  }
}
