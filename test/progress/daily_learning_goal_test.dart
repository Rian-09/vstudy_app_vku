import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_1/features/progress/data/datasources/stats_service.dart';
import 'package:flutter_application_1/features/progress/data/repositories/stats_repository_impl.dart';
import 'package:flutter_application_1/features/progress/domain/usecases/stats_usecases.dart'
    hide StatsService;

import '../support/study_activity_test_backend.dart';

void main() {
  setUp(initializeStudyActivityPreferences);

  test(
    'goals persist by date, update offline, and stay account-scoped',
    () async {
      final backend = StudyActivityTestBackend();
      final sync = backend.createService();
      final stats = StatsService.forTesting(syncService: sync);
      final statistics = StatsUseCases(StatsRepositoryImpl(stats));
      const userId = 'user-1';
      final firstDay = DateTime(2026, 11, 23);
      final nextDay = DateTime(2026, 11, 24);

      await sync.startForUser(userId);
      expect(stats.hasGoalForDate(firstDay), isFalse);
      expect(statistics.hasGoalForDate(firstDay), isFalse);

      await sync.setDailyGoal(firstDay, 60);
      await waitForCondition(() => sync.lastSyncError != null);
      await sync.setDailyGoal(firstDay, 90);
      await waitForCondition(() => backend.requests.length >= 2);

      expect(sync.pendingCount, 1);
      expect(stats.goalMinutesForDate(firstDay), 90);
      expect(statistics.goalMinutesForDate(firstDay), 90);
      expect(stats.hasGoalForDate(nextDay), isFalse);

      await sync.setDailyGoal(nextDay, 30);
      await waitForCondition(() => backend.requests.length >= 3);
      expect(stats.goalMinutesForDate(nextDay), 30);
      expect(statistics.goalMinutesForDate(nextDay), 30);

      backend.online = true;
      await sync.endUserSession();
      final restored = backend.createService();
      await restored.startForUser(userId);
      await waitForCondition(() => restored.pendingCount == 0);

      expect(restored.goalForDate(firstDay), 90);
      expect(restored.goalForDate(nextDay), 30);
      expect(backend.rowsFor('daily_learning_goals'), hasLength(2));
      expect(
        backend
            .rowsFor('daily_learning_goals')
            .singleWhere(
              (row) => row['goal_date'] == '2026-11-23',
            )['goal_minutes'],
        90,
      );

      await restored.endUserSession();
      backend.userId = 'user-2';
      final otherAccount = backend.createService();
      await otherAccount.startForUser('user-2');
      expect(otherAccount.goalForDate(firstDay), isNull);
      await otherAccount.endUserSession();

      stats.dispose();
    },
  );

  test('reports local goal save and goal hydration failures', () async {
    final backend = StudyActivityTestBackend();
    final preferences = await SharedPreferences.getInstance();
    var preferenceReads = 0;
    final failingSave = backend.createService(
      preferencesProvider: () async {
        preferenceReads++;
        if (preferenceReads > 1) throw StateError('local store unavailable');
        return preferences;
      },
    );
    await failingSave.startForUser('user-1');
    final day = DateTime(2026, 11, 23);

    await expectLater(
      failingSave.setDailyGoal(day, 60),
      throwsA(isA<StateError>()),
    );
    expect(failingSave.goalForDate(day), isNull);
    expect(failingSave.pendingCount, 0);
    await failingSave.endUserSession();

    final failingLoad = backend.createService(
      preferencesProvider: () async =>
          throw StateError('local store unavailable'),
    );
    final stats = StatsService.forTesting(syncService: failingLoad);
    await stats.loadGoalForUser('user-1');

    expect(stats.goalLoadError, contains('local store unavailable'));
    expect(stats.hasGoalForDate(day), isFalse);
    stats.dispose();

    final remoteSync = backend.createService();
    final remoteStats = StatsService.forTesting(
      syncService: remoteSync,
      remoteGoalLoader: (_) async =>
          throw StateError('remote load unavailable'),
    );
    await remoteStats.loadGoalForUser('user-1');

    expect(remoteStats.goalLoadError, contains('remote load unavailable'));
    expect(remoteStats.hasGoalForDate(day), isFalse);
    await remoteSync.endUserSession();
    remoteStats.dispose();
  });
}
