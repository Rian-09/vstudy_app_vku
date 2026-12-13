import 'package:material_ui/material_ui.dart';

enum CalendarEventType { classSession, deadline, selfStudy, free }

enum CalendarEventFormat { inClass, selfStudy, online, free }

enum CalendarEventStatus { todo, inProgress, done, cancelled }

extension CalendarEventTypeLabel on CalendarEventType {
  String get label => switch (this) {
    CalendarEventType.classSession => 'Môn học',
    CalendarEventType.deadline => 'Deadline',
    CalendarEventType.selfStudy => 'Tự học',
    CalendarEventType.free => 'Tự do',
  };
}

extension CalendarEventFormatLabel on CalendarEventFormat {
  String get label => switch (this) {
    CalendarEventFormat.inClass => 'Trên lớp',
    CalendarEventFormat.selfStudy => 'Tự học',
    CalendarEventFormat.online => 'Trực tuyến',
    CalendarEventFormat.free => 'Tự do',
  };
}

@immutable
class CalendarEvent {
  const CalendarEvent({
    required this.id,
    required this.title,
    required this.subject,
    required this.type,
    required this.format,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.location,
    required this.note,
    required this.repeat,
    required this.reminder,
    required this.checklist,
    this.status = CalendarEventStatus.todo,
  });

  final String id;
  final String title;
  final String subject;
  final CalendarEventType type;
  final CalendarEventFormat format;
  final DateTime date;
  final TimeOfDay startTime;
  final TimeOfDay endTime;
  final String location;
  final String note;
  final String repeat;
  final String reminder;
  final List<String> checklist;
  final CalendarEventStatus status;

  CalendarEvent copyWith({
    String? title,
    String? subject,
    CalendarEventType? type,
    CalendarEventFormat? format,
    DateTime? date,
    TimeOfDay? startTime,
    TimeOfDay? endTime,
    String? location,
    String? note,
    String? repeat,
    String? reminder,
    List<String>? checklist,
    CalendarEventStatus? status,
  }) {
    return CalendarEvent(
      id: id,
      title: title ?? this.title,
      subject: subject ?? this.subject,
      type: type ?? this.type,
      format: format ?? this.format,
      date: date ?? this.date,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      location: location ?? this.location,
      note: note ?? this.note,
      repeat: repeat ?? this.repeat,
      reminder: reminder ?? this.reminder,
      checklist: checklist ?? this.checklist,
      status: status ?? this.status,
    );
  }

  DateTime get startsAt => DateTime(
    date.year,
    date.month,
    date.day,
    startTime.hour,
    startTime.minute,
  );

  DateTime get endsAt =>
      DateTime(date.year, date.month, date.day, endTime.hour, endTime.minute);

  Duration get duration => endsAt.difference(startsAt);
}

String formatCalendarTime(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}';

List<CalendarEvent> expandCalendarEventsForRange(
  Iterable<CalendarEvent> source,
  DateTime rangeStart,
  DateTime rangeEnd,
) {
  final start = DateTime(rangeStart.year, rangeStart.month, rangeStart.day);
  final end = DateTime(rangeEnd.year, rangeEnd.month, rangeEnd.day);
  final expanded = <CalendarEvent>[];
  for (final event in source) {
    if (!_isWeeklyRepeat(event.repeat)) {
      if (!_calendarDateOnly(event.date).isBefore(start) &&
          !_calendarDateOnly(event.date).isAfter(end)) {
        expanded.add(event);
      }
      continue;
    }
    final firstOccurrence = start.add(
      Duration(days: (event.date.weekday - start.weekday + 7) % 7),
    );
    var occurrence = firstOccurrence.isBefore(_calendarDateOnly(event.date))
        ? firstOccurrence.add(
            Duration(
              days:
                  ((event.date.difference(firstOccurrence).inDays + 6) ~/ 7) *
                  7,
            ),
          )
        : firstOccurrence;
    while (!occurrence.isAfter(end)) {
      expanded.add(event.copyWith(date: occurrence));
      occurrence = occurrence.add(const Duration(days: 7));
    }
  }
  expanded.sort((a, b) => a.startsAt.compareTo(b.startsAt));
  return List.unmodifiable(expanded);
}

bool _isWeeklyRepeat(String repeat) =>
    repeat.toLowerCase().contains('tuần') ||
    repeat.toLowerCase().contains('weekly');

DateTime _calendarDateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);
