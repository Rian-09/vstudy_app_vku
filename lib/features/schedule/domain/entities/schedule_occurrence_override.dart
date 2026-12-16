class ScheduleOccurrenceOverride {
  const ScheduleOccurrenceOverride({
    required this.eventId,
    required this.occurrenceDate,
    this.cancelled = false,
    this.movedToDate,
    this.startMinute,
    this.endMinute,
    this.room,
  });

  final String eventId;
  final DateTime occurrenceDate;
  final bool cancelled;
  final DateTime? movedToDate;
  final int? startMinute;
  final int? endMinute;
  final String? room;

  String get key => '$eventId|${occurrenceDate.year}-'
      '${occurrenceDate.month.toString().padLeft(2, '0')}-'
      '${occurrenceDate.day.toString().padLeft(2, '0')}';
}
