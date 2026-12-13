import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/features/progress/data/models/study_activity_interval.dart';

void main() {
  group('aggregateStudyMinutes', () {
    test('splits active intervals at local midnight', () {
      final totals = aggregateStudyMinutes([
        StudyActivityInterval(
          clientEventId: 'reading-1',
          activityType: 'read',
          startedAt: DateTime(2026, 11, 23, 23, 50),
          endedAt: DateTime(2026, 11, 24, 0, 20),
        ),
      ]);

      expect(totals[DateTime(2026, 11, 23)], 10);
      expect(totals[DateTime(2026, 11, 24)], 20);
    });

    test('counts duplicate local and remote copies once', () {
      final interval = StudyActivityInterval(
        clientEventId: 'quiz-segment-1',
        activityType: 'quiz',
        startedAt: DateTime(2026, 11, 23, 10),
        endedAt: DateTime(2026, 11, 23, 10, 5),
      );

      final totals = aggregateStudyMinutes([interval, interval]);

      expect(totals[DateTime(2026, 11, 23)], 5);
    });

    test(
      'excludes foreground and sums sub-minute intervals before rounding',
      () {
        final totals = aggregateStudyMinutes([
          StudyActivityInterval(
            clientEventId: 'short-1',
            activityType: 'read',
            startedAt: DateTime(2026, 11, 23, 10),
            endedAt: DateTime(2026, 11, 23, 10, 0, 40),
          ),
          StudyActivityInterval(
            clientEventId: 'short-2',
            activityType: 'quiz',
            startedAt: DateTime(2026, 11, 23, 10, 1),
            endedAt: DateTime(2026, 11, 23, 10, 1, 40),
          ),
          StudyActivityInterval(
            clientEventId: 'foreground-1',
            activityType: 'foreground',
            startedAt: DateTime(2026, 11, 23, 10),
            endedAt: DateTime(2026, 11, 23, 11),
          ),
        ]);

        expect(totals[DateTime(2026, 11, 23)], 1);
      },
    );
  });
}
