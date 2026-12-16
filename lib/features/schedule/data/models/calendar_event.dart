import 'package:material_ui/material_ui.dart';

import '../../domain/entities/schedule_occurrence_override.dart';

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
  DateTime rangeEnd, {
  Iterable<ScheduleOccurrenceOverride> overrides = const [],
}) {
  final start = DateTime(rangeStart.year, rangeStart.month, rangeStart.day);
  final end = DateTime(rangeEnd.year, rangeEnd.month, rangeEnd.day);
  final expanded = <CalendarEvent>[];
  final sourceEvents = source.toList(growable: false);
  final overrideByKey = {for (final value in overrides) value.key: value};
  for (final event in source) {
    if (!_isWeeklyRepeat(event.repeat)) {
      if (!_calendarDateOnly(event.date).isBefore(start) &&
          !_calendarDateOnly(event.date).isAfter(end)) {
        _addOccurrence(expanded, event, event.date, overrideByKey);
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
      _addOccurrence(expanded, event, occurrence, overrideByKey);
      occurrence = occurrence.add(const Duration(days: 7));
    }
  }
  // A moved occurrence may now fall inside this range although its original
  // date is outside it. Add it once using the unchanged recurring template.
  for (final override in overrideByKey.values) {
    final movedDate = override.movedToDate;
    if (movedDate == null ||
        _calendarDateOnly(movedDate).isBefore(start) ||
        _calendarDateOnly(movedDate).isAfter(end)) {
      continue;
    }
    final event = sourceEvents
        .where((item) => item.id == override.eventId)
        .firstOrNull;
    if (event == null) continue;
    final occurrence = event.copyWith(date: movedDate);
    if (expanded.any(
      (item) =>
          item.id == event.id &&
          _calendarDateOnly(item.date) == _calendarDateOnly(movedDate),
    )) {
      continue;
    }
    expanded.add(_applyOverride(occurrence, override));
  }
  expanded.sort((a, b) => a.startsAt.compareTo(b.startsAt));
  return List.unmodifiable(expanded);
}

void _addOccurrence(
  List<CalendarEvent> target,
  CalendarEvent event,
  DateTime date,
  Map<String, ScheduleOccurrenceOverride> overrides,
) {
  final override =
      overrides['${event.id}|${_calendarDateOnly(date).toIso8601String().substring(0, 10)}'];
  if (override?.cancelled == true) return;
  final occurrence = event.copyWith(date: date);
  if (override?.movedToDate != null) return;
  target.add(
    override == null ? occurrence : _applyOverride(occurrence, override),
  );
}

CalendarEvent _applyOverride(
  CalendarEvent event,
  ScheduleOccurrenceOverride override,
) {
  final startMinute = override.startMinute;
  final endMinute = override.endMinute;
  return event.copyWith(
    date: override.movedToDate ?? event.date,
    startTime: startMinute == null
        ? event.startTime
        : TimeOfDay(hour: startMinute ~/ 60, minute: startMinute % 60),
    endTime: endMinute == null
        ? event.endTime
        : TimeOfDay(hour: endMinute ~/ 60, minute: endMinute % 60),
    location: override.room ?? event.location,
    repeat: 'Không lặp lại',
  );
}

bool _isWeeklyRepeat(String repeat) =>
    repeat.toLowerCase().contains('tuần') ||
    repeat.toLowerCase().contains('weekly');

DateTime _calendarDateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);
