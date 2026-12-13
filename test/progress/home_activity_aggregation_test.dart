import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/features/progress/data/models/study_activity_interval.dart';
import 'package:flutter_application_1/features/progress/domain/services/foreground_activity_aggregator.dart';

void main() {
  group('aggregateForegroundActivity', () {
    test('formats foreground durations with hours, minutes, and seconds', () {
      expect(formatActivityDuration(3661), '1 giờ 1 phút 1 giây');
      expect(formatActivityDuration(61), '1 phút 1 giây');
      expect(formatActivityDuration(1), '1 giây');
    });

    test('unions foreground and allocates overlapping study time once', () {
      final start = DateTime(2026, 12, 10, 9);
      final result = aggregateForegroundActivity(
        foreground: [
          StudyActivityInterval(
            clientEventId: 'fg1',
            activityType: 'foreground',
            startedAt: start,
            endedAt: start.add(const Duration(minutes: 10)),
          ),
          StudyActivityInterval(
            clientEventId: 'fg2',
            activityType: 'foreground',
            startedAt: start.add(const Duration(minutes: 5)),
            endedAt: start.add(const Duration(minutes: 15)),
          ),
          StudyActivityInterval(
            clientEventId: 'fg1',
            activityType: 'foreground',
            startedAt: start,
            endedAt: start.add(const Duration(minutes: 10)),
          ),
        ],
        study: [
          StudyActivityInterval(
            clientEventId: 'read',
            activityType: 'read',
            startedAt: start,
            endedAt: start.add(const Duration(minutes: 8)),
          ),
          StudyActivityInterval(
            clientEventId: 'qa',
            activityType: 'qa',
            startedAt: start.add(const Duration(minutes: 6)),
            endedAt: start.add(const Duration(minutes: 12)),
          ),
        ],
        periodStart: start,
        periodEnd: start.add(const Duration(minutes: 20)),
      );

      expect(result.totalForegroundSeconds, 15 * 60);
      expect(result.breakdown.map((row) => row.durationSeconds), [
        8 * 60,
        0,
        4 * 60,
        3 * 60,
      ]);
      expect(
        result.breakdown.fold<int>(0, (sum, row) => sum + row.durationSeconds),
        result.totalForegroundSeconds,
      );
    });

    test('clips intervals at the requested local period boundaries', () {
      final dayStart = DateTime(2026, 12, 10);
      final result = aggregateForegroundActivity(
        foreground: [
          StudyActivityInterval(
            clientEventId: 'cross-day',
            activityType: 'foreground',
            startedAt: dayStart.subtract(const Duration(minutes: 3)),
            endedAt: dayStart.add(const Duration(minutes: 4)),
          ),
        ],
        study: const [],
        periodStart: dayStart,
        periodEnd: dayStart.add(const Duration(days: 1)),
      );

      expect(result.totalForegroundSeconds, 4 * 60);
      expect(result.breakdown.last.durationSeconds, 4 * 60);
    });
  });
}
