import 'package:flutter_application_1/features/progress/data/datasources/stats_service.dart';
import 'package:flutter_application_1/features/progress/data/repositories/stats_repository_impl.dart';
import 'package:flutter_application_1/features/progress/domain/usecases/stats_usecases.dart'
    hide StatsService;
import 'package:flutter_application_1/features/quiz/data/datasources/quiz_service.dart';
import 'package:flutter_application_1/features/quiz/data/models/quiz_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/study_activity_test_backend.dart';

void main() {
  setUp(initializeStudyActivityPreferences);

  test(
    'daily, week, month, and semester statistics use real owner intervals',
    () async {
      final backend = StudyActivityTestBackend();
      backend.userId = 'student-a';
      final sync = backend.createService();
      final data = StatsService.forTesting(syncService: sync);
      final stats = StatsUseCases(StatsRepositoryImpl(data));
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      await sync.startForUser('student-a');
      await sync.recordStudyInterval(
        activityType: 'read',
        startedAt: today.add(const Duration(hours: 9)),
        endedAt: today.add(const Duration(hours: 9, minutes: 20)),
        clientEventId: 'today-read',
        startSync: false,
      );
      await sync.recordStudyInterval(
        activityType: 'qa',
        startedAt: today.add(const Duration(hours: 10)),
        endedAt: today.add(const Duration(hours: 10, minutes: 5)),
        clientEventId: 'today-ai',
        startSync: false,
      );

      expect(stats.studyMinutesForDate(today), 25);
      expect(stats.weekTotalMinutes, 25);
      expect(stats.monthTotalMinutes, 25);
      expect(stats.semesterTotalMinutes, 25);
      expect(stats.dayForDate(today).minutes, 25);

      await sync.endUserSession();
      data.dispose();
    },
  );

  test(
    'quiz score metric is unavailable as zero until a real result exists',
    () {
      final previousResults = List<QuizResult>.of(QuizService.recentResults);
      QuizService.recentResults.clear();
      expect(StatsUseCases.averageQuizScore, 0);
      QuizService.recentResults.add(
        QuizResult(
          examId: 'real-exam',
          correctCount: 4,
          wrongCount: 1,
          skippedCount: 0,
          durationMinutes: 5,
          score: 8,
          completedAt: DateTime.now(),
        ),
      );
      expect(StatsUseCases.averageQuizScore, 80);
      QuizService.recentResults
        ..clear()
        ..addAll(previousResults);
    },
  );
}
