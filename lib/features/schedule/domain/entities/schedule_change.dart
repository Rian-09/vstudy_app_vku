enum ScheduleChangeType { cancel, makeup, roomChange, timeChange, exam, other }

enum ScheduleChangeStatus { pending, confirmed, rejected }

class ScheduleChange {
  const ScheduleChange({
    required this.id,
    required this.gmailMessageId,
    required this.type,
    required this.subject,
    required this.originalDate,
    required this.newDate,
    required this.slot,
    required this.room,
    required this.reason,
    required this.confidence,
    required this.status,
  });

  final String id;
  final String gmailMessageId;
  final ScheduleChangeType type;
  final String subject;
  final DateTime? originalDate;
  final DateTime? newDate;
  final String slot;
  final String room;
  final String reason;
  final double confidence;
  final ScheduleChangeStatus status;
}

ScheduleChangeType scheduleChangeTypeFromString(String value) => switch (value) {
  'cancel' => ScheduleChangeType.cancel,
  'makeup' => ScheduleChangeType.makeup,
  'room_change' => ScheduleChangeType.roomChange,
  'time_change' => ScheduleChangeType.timeChange,
  'exam' => ScheduleChangeType.exam,
  _ => ScheduleChangeType.other,
};

DateTime? scheduleChangeDate(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;
