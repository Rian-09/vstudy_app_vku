import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/features/progress/data/models/active_interval_clock.dart';

import '../support/study_activity_test_backend.dart';

void main() {
  setUp(initializeStudyActivityPreferences);

  test(
    'excludes background time and restores the last checkpoint after a kill',
    () async {
      final backend = StudyActivityTestBackend();
      final sync = backend.createService();
      await sync.startForUser('user-1');
      final day = DateTime(2026, 11, 23);
      final clock = ActiveIntervalClock();
      final firstStart = DateTime(2026, 11, 23, 10);

      clock.start(firstStart, clientEventId: 'read-1');
      final firstPause = clock.stop(DateTime(2026, 11, 23, 10, 4))!;
      await sync.recordStudyInterval(
        activityType: 'read',
        documentId: 'document-1',
        startedAt: firstPause.startedAt,
        endedAt: firstPause.endedAt,
        clientEventId: firstPause.clientEventId,
        startSync: false,
      );

      clock.start(DateTime(2026, 11, 23, 10, 14), clientEventId: 'read-2');
      final secondPause = clock.stop(DateTime(2026, 11, 23, 10, 17))!;
      await sync.recordStudyInterval(
        activityType: 'read',
        documentId: 'document-1',
        startedAt: secondPause.startedAt,
        endedAt: secondPause.endedAt,
        clientEventId: secondPause.clientEventId,
        startSync: false,
      );

      clock.start(DateTime(2026, 11, 23, 10, 20), clientEventId: 'read-open');
      final checkpoint = clock.checkpoint(DateTime(2026, 11, 23, 10, 22))!;
      await sync.recordStudyInterval(
        activityType: 'read',
        documentId: 'document-1',
        startedAt: checkpoint.startedAt,
        endedAt: checkpoint.endedAt,
        clientEventId: checkpoint.clientEventId,
        startSync: false,
      );
      await sync.recordStudyInterval(
        activityType: 'read',
        documentId: 'document-1',
        startedAt: checkpoint.startedAt,
        endedAt: checkpoint.endedAt,
        clientEventId: checkpoint.clientEventId,
        startSync: false,
      );

      expect(sync.studyMinutesForDate(day), 9);
      await sync.syncPending();
      await waitForCondition(() => sync.lastSyncError != null);
      await sync.endUserSession();

      backend.online = true;
      final restored = backend.createService();
      await restored.startForUser('user-1');
      await waitForCondition(() => restored.pendingCount == 0);

      expect(restored.studyMinutesForDate(day), 9);
      expect(backend.rowsFor('study_sessions'), hasLength(3));
      expect(
        backend
            .rowsFor('study_sessions')
            .map((row) => row['client_event_id'])
            .toSet(),
        {'read-1', 'read-2', 'read-open'},
      );
    },
  );
}
