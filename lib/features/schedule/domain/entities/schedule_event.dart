enum ScheduleEventType { classSession, deadline, selfStudy, free }

enum ScheduleEventFormat { inClass, selfStudy, online, free }

enum ScheduleEventStatus { todo, inProgress, done, cancelled }

class ScheduleEvent {
  const ScheduleEvent({
    required this.id,
    required this.title,
    required this.subject,
    required this.type,
    required this.format,
    required this.startsAt,
    required this.endsAt,
    required this.location,
    required this.note,
    required this.repeat,
    required this.reminder,
    required this.checklist,
    this.status = ScheduleEventStatus.todo,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String subject;
  final ScheduleEventType type;
  final ScheduleEventFormat format;
  final DateTime startsAt;
  final DateTime endsAt;
  final String location;
  final String note;
  final String repeat;
  final String reminder;
  final List<String> checklist;
  final ScheduleEventStatus status;
  final DateTime? updatedAt;

  ScheduleEvent copyWith({
    String? title,
    String? subject,
    ScheduleEventType? type,
    ScheduleEventFormat? format,
    DateTime? startsAt,
    DateTime? endsAt,
    String? location,
    String? note,
    String? repeat,
    String? reminder,
    List<String>? checklist,
    ScheduleEventStatus? status,
    DateTime? updatedAt,
  }) => ScheduleEvent(
    id: id,
    title: title ?? this.title,
    subject: subject ?? this.subject,
    type: type ?? this.type,
    format: format ?? this.format,
    startsAt: startsAt ?? this.startsAt,
    endsAt: endsAt ?? this.endsAt,
    location: location ?? this.location,
    note: note ?? this.note,
    repeat: repeat ?? this.repeat,
    reminder: reminder ?? this.reminder,
    checklist: checklist ?? this.checklist,
    status: status ?? this.status,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

List<ScheduleEvent> deduplicateScheduleEvents(Iterable<ScheduleEvent> events) {
  final unique = <String, ScheduleEvent>{};
  for (final event in events) {
    final key = scheduleEventOccurrenceKey(event);
    final existing = unique[key];
    if (existing == null ||
        _scheduleStatusPriority(event.status) >
            _scheduleStatusPriority(existing.status)) {
      unique[key] = event;
    }
  }
  return List<ScheduleEvent>.unmodifiable(unique.values);
}

bool areSameScheduleEventOccurrence(
  ScheduleEvent first,
  ScheduleEvent second,
) => scheduleEventOccurrenceKey(first) == scheduleEventOccurrenceKey(second);

String scheduleEventOccurrenceKey(ScheduleEvent event) => [
  event.type.name,
  _normalizeScheduleField(event.title),
  _normalizeScheduleField(event.subject),
  event.startsAt.toIso8601String(),
  event.endsAt.toIso8601String(),
  _normalizeScheduleField(event.location),
  _normalizeScheduleField(event.repeat),
].join('|');

int _scheduleStatusPriority(ScheduleEventStatus status) => switch (status) {
  ScheduleEventStatus.todo => 3,
  ScheduleEventStatus.inProgress => 4,
  ScheduleEventStatus.done => 2,
  ScheduleEventStatus.cancelled => 1,
};

String _normalizeScheduleField(String value) =>
    value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
