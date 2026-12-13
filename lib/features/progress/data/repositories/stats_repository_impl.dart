import '../../domain/repositories/stats_repository.dart';
import '../datasources/stats_service.dart';
import '../models/stats_models.dart';
import '../../domain/services/foreground_activity_aggregator.dart';

class StatsRepositoryImpl implements StatsRepository {
  StatsRepositoryImpl(this._dataSource);

  final StatsService _dataSource;

  @override
  int get dailyGoalMinutes => _dataSource.dailyGoalMinutes;

  @override
  Future<void> setDailyGoalMinutes(int value) =>
      _dataSource.setDailyGoalMinutes(value);

  @override
  Future<void> setDailyGoalForDate(DateTime date, int value) =>
      _dataSource.setDailyGoalMinutes(value, date: date);

  @override
  int goalMinutesForDate(DateTime date) => _dataSource.goalMinutesForDate(date);

  @override
  bool hasGoalForDate(DateTime date) => _dataSource.hasGoalForDate(date);

  @override
  bool isGoalPending(DateTime date) => _dataSource.isGoalPending(date);

  @override
  int studyMinutesForDate(DateTime date) =>
      _dataSource.studyMinutesForDate(date);

  @override
  ForegroundActivityResult foregroundActivityForDate(DateTime date) =>
      _dataSource.foregroundActivityForDate(date);

  @override
  bool get hasPendingSync => _dataSource.hasPendingSync;

  @override
  String? get goalLoadError => _dataSource.goalLoadError;

  @override
  String? get remoteDataError => _dataSource.remoteDataError;

  @override
  String? get syncError => _dataSource.syncError;

  @override
  bool get hasDailyGoal => _dataSource.hasDailyGoal;

  @override
  List<StudyDayStat> get weekDays => _dataSource.weekDays;

  @override
  List<StudyDayStat> get weeklyFocusDays => _dataSource.weeklyFocusDays;

  @override
  List<StudyDayStat> get flashcardReviewDays => _dataSource.flashcardReviewDays;

  @override
  int get weeklyFocusTotalMinutes => _dataSource.weeklyFocusTotalMinutes;

  @override
  List<StudyDayStat> get monthDays => _dataSource.monthDays;

  @override
  List<StudyDayStat> get studiedMonthDays => _dataSource.studiedMonthDays;

  @override
  int get weekTotalMinutes => _dataSource.weekTotalMinutes;

  @override
  int get monthTotalMinutes => _dataSource.monthTotalMinutes;

  @override
  int get semesterTotalMinutes => _dataSource.semesterTotalMinutes;

  @override
  List<StudyActivity> activitiesForDate(DateTime date) =>
      _dataSource.activitiesForDate(date);

  @override
  StudyDayStat dayForDate(DateTime date) => _dataSource.dayForDate(date);
}
