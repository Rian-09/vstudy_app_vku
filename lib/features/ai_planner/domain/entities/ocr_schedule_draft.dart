enum TimetableImportStatus {
  selecting,
  recognizing,
  reviewing,
  saving,
  completed,
  cancelled,
  failed,
}

enum ClassRepeatChoice { none, weekly }

int vkuPeriodStartMinute(int period) {
  const starts = [450, 510, 570, 630, 690, 780, 840, 900, 960, 1020];
  if (period < 1 || period > starts.length) {
    throw ArgumentError.value(period, 'period');
  }
  return starts[period - 1];
}

/// A text block and its image-space bounds returned by OCR.
class RecognizedTimetableBlock {
  const RecognizedTimetableBlock({
    required this.text,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    required this.readingOrder,
  });

  final String text;
  final double left;
  final double top;
  final double right;
  final double bottom;
  final int readingOrder;

  double get centerX => (left + right) / 2;
  double get centerY => (top + bottom) / 2;
}

class ImportSession {
  const ImportSession({
    required this.sourceImage,
    required this.status,
    this.recognizedBlocks = const [],
    this.draft,
    this.diagnostics = const [],
  });

  final String sourceImage;
  final TimetableImportStatus status;
  final List<RecognizedTimetableBlock> recognizedBlocks;
  final WeeklyScheduleDraft? draft;
  final List<String> diagnostics;

  ImportSession copyWith({
    TimetableImportStatus? status,
    List<RecognizedTimetableBlock>? recognizedBlocks,
    WeeklyScheduleDraft? draft,
    List<String>? diagnostics,
    bool clearDraft = false,
  }) => ImportSession(
    sourceImage: sourceImage,
    status: status ?? this.status,
    recognizedBlocks: recognizedBlocks ?? this.recognizedBlocks,
    draft: clearDraft ? null : draft ?? this.draft,
    diagnostics: diagnostics ?? this.diagnostics,
  );
}

class WeeklyScheduleDraft {
  const WeeklyScheduleDraft({
    this.days = weekdays,
    this.periods = timetablePeriods,
    this.entries = const [],
    this.validationIssues = const [],
  });

  static const weekdays = <String>[
    'Thứ hai',
    'Thứ ba',
    'Thứ tư',
    'Thứ năm',
    'Thứ sáu',
    'Thứ bảy',
    'Chủ nhật',
  ];
  static const timetablePeriods = <int>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10];

  final List<String> days;
  final List<int> periods;
  final List<ScheduleEntryDraft> entries;
  final List<String> validationIssues;

  WeeklyScheduleDraft copyWith({
    List<String>? days,
    List<int>? periods,
    List<ScheduleEntryDraft>? entries,
    List<String>? validationIssues,
  }) => WeeklyScheduleDraft(
    days: days ?? this.days,
    periods: periods ?? this.periods,
    entries: entries ?? this.entries,
    validationIssues: validationIssues ?? this.validationIssues,
  );
}

class ScheduleEntryDraft {
  const ScheduleEntryDraft({
    required this.weekday,
    required this.periods,
    required this.subject,
    this.location = '',
    this.note = '',
    this.repeat = ClassRepeatChoice.none,
    this.confidence = 1,
    this.diagnostics = const [],
  });

  /// Monday=1 through Sunday=7, matching [DateTime.weekday].
  final int weekday;
  final List<int> periods;
  final String subject;
  final String location;
  final String note;
  final ClassRepeatChoice repeat;
  final double confidence;
  final List<String> diagnostics;

  ScheduleEntryDraft copyWith({
    int? weekday,
    List<int>? periods,
    String? subject,
    String? location,
    String? note,
    ClassRepeatChoice? repeat,
    double? confidence,
    List<String>? diagnostics,
  }) => ScheduleEntryDraft(
    weekday: weekday ?? this.weekday,
    periods: periods ?? this.periods,
    subject: subject ?? this.subject,
    location: location ?? this.location,
    note: note ?? this.note,
    repeat: repeat ?? this.repeat,
    confidence: confidence ?? this.confidence,
    diagnostics: diagnostics ?? this.diagnostics,
  );
}

/// Legacy date-oriented draft still used by the existing parser API.
class OcrScheduleDraft {
  const OcrScheduleDraft({
    required this.title,
    required this.subject,
    required this.startsAt,
    required this.endsAt,
    this.location = '',
    this.note = '',
    this.timeDetected = true,
  });

  final String title;
  final String subject;
  final DateTime startsAt;
  final DateTime endsAt;
  final String location;
  final String note;
  final bool timeDetected;
}
