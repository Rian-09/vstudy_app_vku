import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/features/progress/data/datasources/stats_service.dart';
import 'package:flutter_application_1/features/progress/data/models/stats_models.dart';
import 'package:flutter_application_1/features/progress/data/repositories/stats_repository_impl.dart';
import 'package:flutter_application_1/features/progress/domain/usecases/stats_usecases.dart'
    hide StatsService;

void main() {
  final service = StatsService.instance;

  test(
    'clamps daily goals and derives weekly, monthly, and semester totals',
    () {
      service.setDailyGoalMinutes(10);
      expect(service.dailyGoalMinutes, 30);
      service.setDailyGoalMinutes(180);
      expect(service.dailyGoalMinutes, 180);
      service.setDailyGoalMinutes(300);
      expect(service.dailyGoalMinutes, 240);
      addTearDown(() => service.setDailyGoalMinutes(120));

      expect(service.weekDays, hasLength(7));
      expect(service.weeklyFocusDays, hasLength(7));
      expect(service.flashcardReviewDays, hasLength(7));
      expect(service.weeklyFocusTotalMinutes, 450);
      expect(
        service.weekTotalMinutes,
        service.weekDays.fold<int>(0, (sum, day) => sum + day.minutes),
      );
      expect(service.monthDays, hasLength(31));
      expect(
        service.monthTotalMinutes,
        service.monthDays.fold<int>(0, (sum, day) => sum + day.minutes),
      );
      expect(service.studiedMonthDays, isNotEmpty);
      expect(service.semesterTotalMinutes, 128 * 60);
    },
  );

  test(
    'looks up activity and study minutes for dates with and without data',
    () {
      expect(service.activitiesForDate(DateTime(2026, 10, 14)), hasLength(3));
      expect(service.activitiesForDate(DateTime(2026, 9, 14)), isEmpty);
      expect(service.dayForDate(DateTime(2026, 10, 12)).minutes, 90);
      expect(service.dayForDate(DateTime(2026, 10, 14)).minutes, 125);
      expect(service.dayForDate(DateTime(2026, 12, 1)).minutes, 0);
    },
  );

  test('repository exposes statistics and forwards goal updates', () {
    final repository = StatsRepositoryImpl(service);
    expect(repository.dailyGoalMinutes, service.dailyGoalMinutes);
    expect(_dayValues(repository.weekDays), _dayValues(service.weekDays));
    expect(
      _dayValues(repository.weeklyFocusDays),
      _dayValues(service.weeklyFocusDays),
    );
    expect(
      _dayValues(repository.flashcardReviewDays),
      _dayValues(service.flashcardReviewDays),
    );
    expect(repository.weeklyFocusTotalMinutes, service.weeklyFocusTotalMinutes);
    expect(_dayValues(repository.monthDays), _dayValues(service.monthDays));
    expect(
      _dayValues(repository.studiedMonthDays),
      _dayValues(service.studiedMonthDays),
    );
    expect(repository.weekTotalMinutes, service.weekTotalMinutes);
    expect(repository.monthTotalMinutes, service.monthTotalMinutes);
    expect(repository.semesterTotalMinutes, service.semesterTotalMinutes);
    expect(
      repository.activitiesForDate(DateTime(2026, 10, 14)),
      service.activitiesForDate(DateTime(2026, 10, 14)),
    );
    expect(
      repository.dayForDate(DateTime(2026, 10, 14)).minutes,
      service.dayForDate(DateTime(2026, 10, 14)).minutes,
    );
    repository.setDailyGoalMinutes(150);
    expect(repository.dailyGoalMinutes, 150);
    addTearDown(() => repository.setDailyGoalMinutes(120));
  });

  test('use cases expose progress data through the repository boundary', () {
    final useCases = StatsUseCases(StatsRepositoryImpl(service));
    expect(useCases.dailyGoalMinutes, service.dailyGoalMinutes);
    expect(useCases.weekDays, hasLength(7));
    expect(useCases.weeklyFocusDays, hasLength(7));
    expect(useCases.flashcardReviewDays, hasLength(7));
    expect(useCases.weeklyFocusTotalMinutes, 450);
    expect(useCases.monthDays, hasLength(31));
    expect(useCases.studiedMonthDays, isNotEmpty);
    expect(useCases.weekTotalMinutes, service.weekTotalMinutes);
    expect(useCases.monthTotalMinutes, service.monthTotalMinutes);
    expect(useCases.semesterTotalMinutes, service.semesterTotalMinutes);
    expect(useCases.activitiesForDate(DateTime(2026, 10, 14)), hasLength(3));
    expect(useCases.dayForDate(DateTime(2026, 10, 14)).minutes, 125);
    expect(StatsUseCases.month, DateTime(2026, 10));
    expect(StatsUseCases.weekStart, DateTime(2026, 10, 12));
  });
}

List<(DateTime, int)> _dayValues(Iterable<StudyDayStat> days) => [
  for (final day in days) (day.date, day.minutes),
];
