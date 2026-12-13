import '../../data/models/stats_models.dart';
import '../../domain/services/foreground_activity_aggregator.dart';

abstract interface class StatsRepository {
  int get dailyGoalMinutes;
  Future<void> setDailyGoalMinutes(int value);
  Future<void> setDailyGoalForDate(DateTime date, int value);
  int goalMinutesForDate(DateTime date);
  bool hasGoalForDate(DateTime date);
  bool isGoalPending(DateTime date);
  int studyMinutesForDate(DateTime date);
  ForegroundActivityResult foregroundActivityForDate(DateTime date);
  bool get hasPendingSync;
  String? get goalLoadError;
  String? get remoteDataError;
  String? get syncError;
  bool get hasDailyGoal;
  List<StudyDayStat> get weekDays;
  List<StudyDayStat> get weeklyFocusDays;
  List<StudyDayStat> get flashcardReviewDays;
  int get weeklyFocusTotalMinutes;
  List<StudyDayStat> get monthDays;
  List<StudyDayStat> get studiedMonthDays;
  int get weekTotalMinutes;
  int get monthTotalMinutes;
  int get semesterTotalMinutes;
  List<StudyActivity> activitiesForDate(DateTime date);
  StudyDayStat dayForDate(DateTime date);
}
