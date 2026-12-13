class StudyActivityInterval {
  const StudyActivityInterval({
    required this.clientEventId,
    required this.activityType,
    required this.startedAt,
    required this.endedAt,
    this.subject,
  });

  final String clientEventId;
  final String activityType;
  final DateTime startedAt;
  final DateTime endedAt;
  final String? subject;
}

Map<DateTime, int> aggregateStudyMinutes(
  Iterable<StudyActivityInterval> intervals,
) {
  final uniqueIntervals = <String, StudyActivityInterval>{};
  for (final interval in intervals) {
    if (interval.endedAt.isAfter(interval.startedAt) &&
        const {
          'read',
          'summary',
          'qa',
          'quiz',
        }.contains(interval.activityType)) {
      uniqueIntervals[interval.clientEventId] = interval;
    }
  }

  final secondsByDate = <DateTime, int>{};
  for (final interval in uniqueIntervals.values) {
    var segmentStart = interval.startedAt.toLocal();
    final end = interval.endedAt.toLocal();
    while (segmentStart.isBefore(end)) {
      final date = DateTime(
        segmentStart.year,
        segmentStart.month,
        segmentStart.day,
      );
      final nextDate = DateTime(date.year, date.month, date.day + 1);
      final segmentEnd = end.isBefore(nextDate) ? end : nextDate;
      final seconds = segmentEnd.difference(segmentStart).inSeconds;
      secondsByDate.update(
        date,
        (total) => total + seconds,
        ifAbsent: () => seconds,
      );
      segmentStart = segmentEnd;
    }
  }

  return {
    for (final entry in secondsByDate.entries)
      entry.key: entry.value ~/ Duration.secondsPerMinute,
  };
}
