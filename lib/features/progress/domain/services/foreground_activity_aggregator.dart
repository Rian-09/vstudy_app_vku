import '../../data/models/study_activity_interval.dart';
import '../../data/models/stats_models.dart';

class ForegroundActivityResult {
  const ForegroundActivityResult({
    required this.totalForegroundSeconds,
    required this.breakdown,
  });

  final int totalForegroundSeconds;
  final List<ActivityDuration> breakdown;
}

String formatActivityDuration(int seconds) {
  final hours = seconds ~/ 3600;
  final minutes = seconds % 3600 ~/ 60;
  final remainingSeconds = seconds % 60;
  if (hours > 0) return '$hours giờ $minutes phút $remainingSeconds giây';
  if (minutes > 0) return '$minutes phút $remainingSeconds giây';
  return '$remainingSeconds giây';
}

/// Unions foreground time, then attributes each second to at most one activity.
/// Activity priority is read, quiz, AI, then other when intervals overlap.
ForegroundActivityResult aggregateForegroundActivity({
  required Iterable<StudyActivityInterval> foreground,
  required Iterable<StudyActivityInterval> study,
  required DateTime periodStart,
  required DateTime periodEnd,
}) {
  if (!periodEnd.isAfter(periodStart)) {
    return const ForegroundActivityResult(
      totalForegroundSeconds: 0,
      breakdown: [],
    );
  }
  final foregroundRows = _dedupeAndClip(foreground, periodStart, periodEnd);
  final studyRows = _dedupeAndClip(study, periodStart, periodEnd);
  final boundaries = <DateTime>{};
  for (final row in [...foregroundRows, ...studyRows]) {
    boundaries
      ..add(row.startedAt)
      ..add(row.endedAt);
  }
  final points = boundaries.toList()..sort();
  var total = 0;
  final categories = <String, int>{'read': 0, 'quiz': 0, 'ai': 0, 'other': 0};
  for (var i = 0; i + 1 < points.length; i++) {
    final start = points[i];
    final end = points[i + 1];
    if (!end.isAfter(start) ||
        !foregroundRows.any(
          (row) => !row.startedAt.isAfter(start) && !row.endedAt.isBefore(end),
        )) {
      continue;
    }
    final seconds = end.difference(start).inSeconds;
    if (seconds <= 0) continue;
    total += seconds;
    final activeTypes = studyRows
        .where(
          (row) => !row.startedAt.isAfter(start) && !row.endedAt.isBefore(end),
        )
        .map((row) => row.activityType)
        .toSet();
    final type = activeTypes.contains('read')
        ? 'read'
        : activeTypes.contains('quiz')
        ? 'quiz'
        : activeTypes.any((value) => value == 'qa' || value == 'summary')
        ? 'ai'
        : 'other';
    categories[type] = categories[type]! + seconds;
  }
  const labels = {'read': 'read', 'quiz': 'quiz', 'ai': 'ai', 'other': 'other'};
  return ForegroundActivityResult(
    totalForegroundSeconds: total,
    breakdown: [
      for (final entry in categories.entries)
        ActivityDuration(
          activityType: labels[entry.key]!,
          durationSeconds: entry.value,
        ),
    ],
  );
}

List<StudyActivityInterval> _dedupeAndClip(
  Iterable<StudyActivityInterval> source,
  DateTime periodStart,
  DateTime periodEnd,
) {
  final unique = <String, StudyActivityInterval>{};
  for (final row in source) {
    final start = row.startedAt.isAfter(periodStart)
        ? row.startedAt
        : periodStart;
    final end = row.endedAt.isBefore(periodEnd) ? row.endedAt : periodEnd;
    if (!end.isAfter(start)) continue;
    unique[row.clientEventId] = StudyActivityInterval(
      clientEventId: row.clientEventId,
      activityType: row.activityType,
      startedAt: start,
      endedAt: end,
    );
  }
  return unique.values.toList(growable: false);
}
