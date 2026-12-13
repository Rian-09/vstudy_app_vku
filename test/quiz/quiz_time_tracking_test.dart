import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/features/progress/data/models/active_interval_clock.dart';

import '../support/study_activity_test_backend.dart';

void main() {
  setUp(initializeStudyActivityPreferences);

  test(
    'persists active quiz duration once across a pause and offline retry',
    () async {
      final backend = StudyActivityTestBackend();
      final sync = backend.createService();
      await sync.startForUser('user-1');
      final day = DateTime(2026, 11, 23);
      final attemptId = 'e09d5d0c-6e16-47e8-90d9-09f3463e1a67';
      final clock = ActiveIntervalClock();

      clock.start(DateTime(2026, 11, 23, 10), clientEventId: 'quiz-1');
      final firstPause = clock.stop(DateTime(2026, 11, 23, 10, 4))!;
      clock.start(DateTime(2026, 11, 23, 10, 14), clientEventId: 'quiz-2');
      final completed = clock.stop(DateTime(2026, 11, 23, 10, 17))!;
      expect(clock.stop(DateTime(2026, 11, 23, 10, 18)), isNull);

      await sync.enqueueQuizAttempt(
        attemptId: attemptId,
        payload: {
          'quiz_id': 'quiz-id',
          'started_at': firstPause.startedAt.toUtc().toIso8601String(),
          'completed_at': completed.endedAt.toUtc().toIso8601String(),
          'duration_seconds': 420,
        },
      );
      await sync.enqueueAttemptAnswers(
        attemptId: attemptId,
        answers: [
          {'question_id': 'question-1', 'selected_option_index': 1},
        ],
      );
      for (final interval in [firstPause, completed]) {
        await sync.recordStudyInterval(
          activityType: 'quiz',
          quizAttemptId: attemptId,
          queueDependencyId: attemptId,
          startedAt: interval.startedAt,
          endedAt: interval.endedAt,
          clientEventId: interval.clientEventId,
          startSync: false,
        );
      }

      expect(sync.studyMinutesForDate(day), 7);
      await sync.syncPending();
      await waitForCondition(() => sync.lastSyncError != null);
      await sync.endUserSession();

      backend.online = true;
      final restored = backend.createService();
      await restored.startForUser('user-1');
      await waitForCondition(() => restored.pendingCount == 0);
      await restored.syncPending();

      expect(restored.studyMinutesForDate(day), 7);
      expect(backend.rowsFor('quiz_attempts'), hasLength(1));
      expect(backend.rowsFor('quiz_attempts').single['id'], attemptId);
      expect(
        backend.rowsFor('quiz_attempts').single['started_at'],
        firstPause.startedAt.toUtc().toIso8601String(),
      );
      expect(
        backend.rowsFor('quiz_attempts').single['completed_at'],
        completed.endedAt.toUtc().toIso8601String(),
      );
      expect(backend.rowsFor('quiz_attempts').single['duration_seconds'], 420);
      expect(backend.rowsFor('study_sessions'), hasLength(2));
      expect(
        backend
            .rowsFor('study_sessions')
            .every((row) => row['quiz_attempt_id'] == attemptId),
        isTrue,
      );
    },
  );

  test(
    'retains the last quiz checkpoint when the process exits abruptly',
    () async {
      final backend = StudyActivityTestBackend();
      final sync = backend.createService();
      await sync.startForUser('user-1');
      final startedAt = DateTime(2026, 11, 23, 11);
      final clock = ActiveIntervalClock()
        ..start(startedAt, clientEventId: 'quiz-open');
      final checkpoint = clock.checkpoint(DateTime(2026, 11, 23, 11, 3))!;

      await sync.recordStudyInterval(
        activityType: 'quiz',
        startedAt: checkpoint.startedAt,
        endedAt: checkpoint.endedAt,
        clientEventId: checkpoint.clientEventId,
        startSync: false,
      );
      await sync.endUserSession();

      backend.online = true;
      final restored = backend.createService();
      await restored.startForUser('user-1');
      await waitForCondition(() => restored.pendingCount == 0);

      expect(restored.studyMinutesForDate(DateTime(2026, 11, 23)), 3);
      expect(backend.rowsFor('study_sessions'), hasLength(1));
      expect(
        backend.rowsFor('study_sessions').single['client_event_id'],
        'quiz-open',
      );
    },
  );
}
