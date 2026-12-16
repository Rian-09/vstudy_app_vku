import 'package:flutter/foundation.dart';

import '../models/stats_models.dart';
import '../../../quiz/data/datasources/quiz_service.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'study_session_service.dart';
import 'study_activity_sync_service.dart';
import '../../domain/services/foreground_activity_aggregator.dart';
import '../models/study_activity_interval.dart';

class StatsService extends ChangeNotifier {
  StatsService._({StudyActivitySyncService? syncService, this.remoteGoalLoader})
    : _syncService = syncService ?? StudyActivitySyncService.instance {
    _syncService.addListener(notifyListeners);
  }

  @visibleForTesting
  factory StatsService.forTesting({
    required StudyActivitySyncService syncService,
    Future<void> Function(String userId)? remoteGoalLoader,
  }) => StatsService._(
    syncService: syncService,
    remoteGoalLoader: remoteGoalLoader,
  );

  static final StatsService instance = StatsService._();

  final StudyActivitySyncService _syncService;
  @visibleForTesting
  final Future<void> Function(String userId)? remoteGoalLoader;
  final Map<DateTime, List<StudyActivity>> _remoteActivitiesByDate = {};
  final Map<String, List<double>> _remoteDocumentProgressBySubject = {};
  final Map<String, List<double>> _remoteQuizScoresBySubject = {};
  final Map<String, int> _remoteQuizAttemptsBySubject = {};
  final Map<String, int> _remoteCreditsBySubject = {};
  final Map<String, List<int>> _remoteDeadlineCountsBySubject = {};
  int _remoteOverdueDeadlineCount = 0;
  int? _remoteAverageQuizScore;
  bool _remoteLoaded = false;
  String? _goalLoadError;
  String? _remoteDataError;

  int get dailyGoalMinutes => goalMinutesForDate(DateTime.now());
  bool get hasDailyGoal => hasGoalForDate(DateTime.now());
  String? get goalLoadError => _goalLoadError;
  String? get remoteDataError => _remoteDataError;
  String? get syncError => _syncService.lastSyncError;
  bool get hasPendingSync => _syncService.hasPendingChanges;

  int goalMinutesForDate(DateTime date) =>
      _syncService.goalForDate(date) ?? 120;

  bool hasGoalForDate(DateTime date) => _syncService.goalForDate(date) != null;

  bool isGoalPending(DateTime date) => _syncService.isGoalPending(date);

  int studyMinutesForDate(DateTime date) => _studyMinutesForDate(date);

  ForegroundActivityResult foregroundActivityForDate(DateTime date) {
    final start = DateTime(date.year, date.month, date.day);
    final end = start.add(const Duration(days: 1));
    final sessionService = StudySessionService.instance;
    final foregroundRecords = [
      ...sessionService.records,
      ?sessionService.activeRecord,
    ];
    final foreground = foregroundRecords.map(
      (record) => StudyActivityInterval(
        clientEventId: record.eventId,
        activityType: 'foreground',
        startedAt: record.startedAt,
        endedAt: record.endedAt,
      ),
    );
    return aggregateForegroundActivity(
      foreground: foreground,
      study: _syncService.activityIntervals,
      periodStart: start,
      periodEnd: end,
    );
  }

  ForegroundActivityResult foregroundActivityForRange(
    DateTime periodStart,
    DateTime periodEnd,
  ) {
    final sessionService = StudySessionService.instance;
    final foreground = [...sessionService.records, ?sessionService.activeRecord]
        .map(
          (record) => StudyActivityInterval(
            clientEventId: record.eventId,
            activityType: 'foreground',
            startedAt: record.startedAt,
            endedAt: record.endedAt,
          ),
        );
    return aggregateForegroundActivity(
      foreground: foreground,
      study: _syncService.activityIntervals,
      periodStart: periodStart,
      periodEnd: periodEnd,
    );
  }

  List<StudySessionRecord> get sessionRecords =>
      StudySessionService.instance.records;

  int get todayMinutes => _studyMinutesForDate(DateTime.now());

  int get currentStreak {
    var streak = 0;
    var date = DateTime.now();
    while (_studyMinutesForDate(date) > 0) {
      streak++;
      date = date.subtract(const Duration(days: 1));
    }
    return streak;
  }

  int get bestStreak {
    final dates = _syncService.studyDates.toList()..sort();
    var best = 0;
    var current = 0;
    DateTime? previous;
    for (final date in dates) {
      if (previous != null && date.difference(previous).inDays == 1) {
        current++;
      } else {
        current = 1;
      }
      if (current > best) best = current;
      previous = date;
    }
    return best;
  }

  Future<void> setDailyGoalMinutes(int value, {DateTime? date}) async {
    final minutes = value.clamp(30, 240);
    await _syncService.setDailyGoal(date ?? DateTime.now(), minutes);
    _goalLoadError = null;
    notifyListeners();
  }

  Future<void> loadGoalForUser(String userId) async {
    try {
      final sync = _syncService;
      await sync.startForUser(userId);
      final remoteGoalLoader = this.remoteGoalLoader;
      if (remoteGoalLoader == null) {
        await sync.hydrateGoals(Supabase.instance.client);
      } else {
        await remoteGoalLoader(userId);
      }
      _goalLoadError = null;
    } catch (error) {
      _goalLoadError = error.toString();
    } finally {
      notifyListeners();
    }
  }

  static DateTime get weekStart {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day - (now.weekday - 1));
  }

  static DateTime get month {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  static int get selectedMonthDay => DateTime.now().day;
  static int get weeklyGoalMinutes => instance.weekDays.fold(
    0,
    (total, day) =>
        total +
        (instance.hasGoalForDate(day.date)
            ? instance.goalMinutesForDate(day.date)
            : 0),
  );
  static int get todayStudyMinutes => instance.todayMinutes;
  static int get goalDaysMetThisWeek => instance.weekDays
      .where(
        (day) =>
            instance.hasGoalForDate(day.date) &&
            day.minutes >= instance.goalMinutesForDate(day.date),
      )
      .length;
  static int get bestStreakDays => instance.bestStreak;
  static const semesterGoalHours = 0;
  static int get semesterTotalHours => instance.semesterTotalMinutes ~/ 60;
  static int get streakDays => instance.currentStreak;
  static int get focusSessions => instance._focusIntervalsForWeek.length;

  static List<double> get semesterWeeklyHours =>
      instance._realSemesterWeeklyHours;

  static List<int> get weeklyFocusMinutes =>
      instance.weekDays.map((day) => day.minutes).toList(growable: false);
  static int get focusSessionCount => instance._focusIntervalsForWeek.length;
  static String get focusBestDay {
    final days = instance.weekDays;
    if (days.isEmpty) return 'Chưa có dữ liệu';
    final best = days.reduce((a, b) => a.minutes >= b.minutes ? a : b);
    return _weekdayName(best.date.weekday);
  }

  static String get focusBestSession {
    final sessions = instance._focusIntervalsForWeek;
    if (sessions.isEmpty) return 'Chưa có dữ liệu';
    final best = sessions.reduce(
      (a, b) =>
          a.endedAt.difference(a.startedAt).inSeconds >=
              b.endedAt.difference(b.startedAt).inSeconds
          ? a
          : b,
    );
    return '${_formatClock(best.startedAt)} - ${_formatClock(best.endedAt)}';
  }

  static int get focusAverageMinutes {
    final records = instance._focusIntervalsForWeek;
    if (records.isEmpty) return 0;
    return records.fold(
          0,
          (sum, item) =>
              sum + item.endedAt.difference(item.startedAt).inMinutes,
        ) ~/
        records.length;
  }

  static const flashcardsReviewedToday = 0;
  static const flashcardsMasteredToday = 0;
  static const flashcardsDueToday = 0;
  static const flashcardsReviewedThisWeek = 0;
  static const flashcardsTotal = 0;
  static const flashcardReviewMinutesByDay = <int>[];
  static const flashcardTopics = <FlashcardTopicStat>[];

  static const quizErrorCategories = <ReviewErrorStat>[];

  static const commonQuizMistakes = <StudyInsight>[];

  static const examOverallProgress = 0.0;
  static const examDaysRemaining = 0;
  static const examWeeklyHoursGoal = 0;
  static const examWeeklyHours = 0.0;
  static const examSubjects = <ChapterProgress>[];
  static const examInsights = <StudyInsight>[];

  List<SubjectStudyStats> get subjects {
    final intervals = _syncService.activityIntervals;
    if (_remoteDocumentProgressBySubject.isEmpty &&
        _remoteQuizScoresBySubject.isEmpty) {
      return const [];
    }
    final subjectNames = {
      ..._remoteDocumentProgressBySubject.keys,
      ..._remoteQuizScoresBySubject.keys,
    };
    return subjectNames
        .map((name) {
          final progressValues =
              _remoteDocumentProgressBySubject[name] ?? const [];
          final progress = progressValues.isEmpty
              ? 0.0
              : progressValues.reduce((first, second) => first + second) /
                    progressValues.length;
          final subjectIntervals = intervals.where(
            (interval) => _activityMatchesSubject(interval.subject, name),
          );
          final minutes = subjectIntervals.fold<int>(
            0,
            (total, interval) =>
                total +
                interval.endedAt.difference(interval.startedAt).inMinutes,
          );
          final scores = _remoteQuizScoresBySubject[name] ?? const [];
          final quizScore = scores.isEmpty
              ? 0
              : scores
                        .map((score) => score <= 10 ? score * 10 : score)
                        .reduce((first, second) => first + second)
                        .round() ~/
                    scores.length;
          final quizCount = _remoteQuizAttemptsBySubject[name] ?? 0;
          return SubjectStudyStats(
            name: name,
            credits: _remoteCreditsBySubject[name] ?? 0,
            minutes: minutes,
            quizScore: quizScore,
            flashcardCount: 0,
            completedExercises: quizCount,
            totalExercises: quizCount,
            chapters: progressValues.isEmpty
                ? const []
                : [ChapterProgress(title: 'Tài liệu', progress: progress)],
          );
        })
        .toList(growable: false)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  bool _activityMatchesSubject(String? rawSubject, String subjectName) {
    final value = rawSubject?.trim();
    if (value == null || value.isEmpty) return false;
    if (value.toLowerCase() == subjectName.toLowerCase()) return true;
    for (final subject in QuizService.subjects) {
      if (subject.name.toLowerCase() == subjectName.toLowerCase()) {
        return value == subject.id;
      }
    }
    return false;
  }

  int get overdueDeadlineCount =>
      _remoteLoaded ? _remoteOverdueDeadlineCount : 0;

  int get deadlineCompletionPercent {
    if (!_remoteLoaded) return 0;
    final completed = _remoteDeadlineCountsBySubject.values.fold<int>(
      0,
      (total, counts) => total + counts[0],
    );
    final total = _remoteDeadlineCountsBySubject.values.fold<int>(
      0,
      (sum, counts) => sum + counts[1],
    );
    return total == 0 ? 0 : (completed * 100 / total).round();
  }

  static const semesterInsights = <StudyInsight>[];

  List<StudyDayStat> get weekDays => List.generate(
    7,
    (index) => StudyDayStat(
      date: weekStart.add(Duration(days: index)),
      minutes: _studyMinutesForDate(weekStart.add(Duration(days: index))),
    ),
  );

  List<StudyDayStat> get activityWeekDays => List.generate(7, (index) {
    final date = weekStart.add(Duration(days: index));
    return StudyDayStat(
      date: date,
      minutes: foregroundActivityForDate(date).totalForegroundSeconds ~/ 60,
    );
  });

  List<StudyDayStat> get weeklyFocusDays => List.generate(
    7,
    (index) => StudyDayStat(
      date: weekStart.add(Duration(days: index)),
      minutes: _studyMinutesForDate(weekStart.add(Duration(days: index))),
    ),
  );

  List<StudyDayStat> get flashcardReviewDays => List.generate(
    7,
    (index) =>
        StudyDayStat(date: weekStart.add(Duration(days: index)), minutes: 0),
  );

  int get weeklyFocusTotalMinutes =>
      weekDays.fold(0, (total, day) => total + day.minutes);

  List<StudyDayStat> get monthDays =>
      List.generate(DateTime(month.year, month.month + 1, 0).day, (index) {
        final day = index + 1;
        return StudyDayStat(
          date: DateTime(month.year, month.month, day),
          minutes: _studyMinutesForDate(DateTime(month.year, month.month, day)),
        );
      });

  List<StudyDayStat> get activityMonthDays =>
      List.generate(DateTime(month.year, month.month + 1, 0).day, (index) {
        final date = DateTime(month.year, month.month, index + 1);
        return StudyDayStat(
          date: date,
          minutes: foregroundActivityForDate(date).totalForegroundSeconds ~/ 60,
        );
      });

  List<StudyDayStat> get studiedMonthDays =>
      monthDays.where((day) => day.minutes > 0).toList(growable: false);

  int get weekTotalMinutes =>
      weekDays.fold(0, (total, day) => total + day.minutes);

  int get monthTotalMinutes =>
      monthDays.fold(0, (total, day) => total + day.minutes);

  int get semesterTotalMinutes {
    final now = DateTime.now();
    final start = DateTime(now.month >= 8 ? now.year : now.year - 1, 8);
    return _syncService.studyDates
        .where((date) => !date.isBefore(start))
        .fold(0, (total, date) => total + _studyMinutesForDate(date));
  }

  List<double> get _realSemesterWeeklyHours {
    final now = DateTime.now();
    final currentWeekStart = DateTime(
      now.year,
      now.month,
      now.day - now.weekday + 1,
    );
    return List.generate(12, (index) {
      final start = currentWeekStart.subtract(Duration(days: (11 - index) * 7));
      final minutes = List.generate(7, (offset) {
        final date = start.add(Duration(days: offset));
        return _studyMinutesForDate(date);
      }).fold<int>(0, (sum, value) => sum + value);
      return minutes / 60;
    }, growable: false);
  }

  int get averageQuizScore {
    if (_remoteLoaded) return _remoteAverageQuizScore ?? 0;
    final results = QuizService.recentResults;
    if (results.isEmpty) return 0;
    final average =
        results.fold<double>(
          0,
          (total, result) =>
              total + (result.score <= 10 ? result.score * 10 : result.score),
        ) /
        results.length;
    return average.round();
  }

  List<StudyActivity> activitiesForDate(DateTime date) {
    final dayStart = DateTime(date.year, date.month, date.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    final activities = <StudyActivity>[];
    for (final interval in _syncService.activityIntervals) {
      final start = interval.startedAt.isAfter(dayStart)
          ? interval.startedAt
          : dayStart;
      final end = interval.endedAt.isBefore(dayEnd) ? interval.endedAt : dayEnd;
      if (!end.isAfter(start)) continue;
      final type = switch (interval.activityType) {
        'read' => 'Đọc tài liệu',
        'quiz' => 'Làm quiz',
        'qa' => 'Hỏi đáp với AI',
        'summary' => 'Tóm tắt với AI',
        _ => 'Hoạt động học',
      };
      activities.add(
        StudyActivity(
          time: _formatTime(start.hour, start.minute),
          title: type,
          description: interval.subject?.trim().isNotEmpty == true
              ? interval.subject!.trim()
              : 'Đã ghi nhận từ hoạt động thực tế',
          durationMinutes: end.difference(start).inMinutes,
        ),
      );
    }
    activities.sort((a, b) => a.time.compareTo(b.time));
    return activities;
  }

  List<StudyActivityInterval> get _focusIntervalsForWeek {
    final start = weekStart;
    final end = start.add(const Duration(days: 7));
    return _syncService.activityIntervals
        .where((interval) {
          return interval.startedAt.isBefore(end) &&
              interval.endedAt.isAfter(start);
        })
        .toList(growable: false);
  }

  int _studyMinutesForDate(DateTime date) {
    return _syncService.studyMinutesForDate(date);
  }

  Future<void> hydrateFromSupabase(SupabaseClient client) async {
    final userId = client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Vui lòng đăng nhập để tải thống kê học tập.');
    }
    _remoteDataError = null;
    try {
      final sync = _syncService;
      await sync.startForUser(userId);
      await sync.hydrateGoals(client);
      _goalLoadError = null;
      await sync.hydrateActivityIntervals(client);
      await sync.hydrateForegroundSessions(client);
    } catch (error) {
      _remoteDataError = error.toString();
      notifyListeners();
      rethrow;
    }
    late final List<dynamic> deadlineRows;
    late final List<dynamic> attemptRows;
    late final List<dynamic> documentProgressRows;
    try {
      deadlineRows = await client
          .from('deadlines')
          .select(
            'title, subject_name, event_type, starts_at, ends_at, location, '
            'status, due_at',
          )
          .eq('owner_id', userId)
          .order('starts_at');
      attemptRows = await client
          .from('quiz_attempts')
          .select('score, completed_at, duration_seconds, quizzes(subject_id, subjects(name, credits))')
          .eq('owner_id', userId)
          .not('score', 'is', null);
      documentProgressRows = await client
          .from('document_progress')
          .select('progress, documents(subject_id, subjects(name, credits))')
          .eq('owner_id', userId);
    } catch (error) {
      _remoteDataError = error.toString();
      notifyListeners();
      rethrow;
    }

    _remoteActivitiesByDate.clear();
    _remoteDocumentProgressBySubject.clear();
    _remoteQuizScoresBySubject.clear();
    _remoteQuizAttemptsBySubject.clear();
    _remoteCreditsBySubject.clear();
    _remoteDeadlineCountsBySubject.clear();
    _remoteOverdueDeadlineCount = 0;
    for (final raw in deadlineRows) {
      final row = Map<String, dynamic>.from(raw);
      final subjectName = (row['subject_name'] as String?)?.trim();
      if (row['event_type'] == 'deadline') {
        final name = subjectName?.isNotEmpty == true ? subjectName! : 'Khác';
        final counts = _remoteDeadlineCountsBySubject.putIfAbsent(
          name,
          () => [0, 0],
        );
        counts[1]++;
        if (row['status'] == 'done') counts[0]++;
        final dueAt = DateTime.tryParse(row['due_at'] as String? ?? '');
        if (dueAt != null &&
            dueAt.isBefore(DateTime.now()) &&
            row['status'] != 'done' &&
            row['status'] != 'cancelled' &&
            row['status'] != 'canceled') {
          _remoteOverdueDeadlineCount++;
        }
        continue;
      }
      final startsAt = DateTime.tryParse(row['starts_at'] as String? ?? '');
      final endsAt = DateTime.tryParse(row['ends_at'] as String? ?? '');
      if (startsAt == null || endsAt == null) continue;
      final date = _dateKey(startsAt);
      final duration = endsAt.difference(startsAt).inMinutes.clamp(0, 24 * 60);
      _remoteActivitiesByDate
          .putIfAbsent(date, () => [])
          .add(
            StudyActivity(
              time: _formatTime(startsAt.hour, startsAt.minute),
              title: row['title'] as String? ?? 'Lịch học',
              description: [
                row['subject_name'] as String? ?? '',
                row['location'] as String? ?? '',
              ].where((value) => value.isNotEmpty).join(' · '),
              durationMinutes: duration,
            ),
          );
    }
    final scores = attemptRows
        .map((row) => row['score'])
        .whereType<num>()
        .map((score) => score.toDouble())
        .toList();
    _remoteAverageQuizScore = scores.isEmpty
        ? null
        : scores
                  .map((score) => score <= 10 ? score * 10 : score)
                  .reduce((first, second) => first + second)
                  .round() ~/
              scores.length;
    for (final raw in documentProgressRows) {
      final row = Map<String, dynamic>.from(raw);
      final document = row['documents'];
      final subject = document is Map<String, dynamic>
          ? document['subjects']
          : null;
      final subjectName = subject is Map ? subject['name'] as String? : null;
      final progress = (row['progress'] as num?)?.toDouble();
      if (subjectName == null || progress == null || progress <= 0) continue;
      final normalizedName = subjectName.trim();
      _remoteDocumentProgressBySubject
          .putIfAbsent(normalizedName, () => [])
          .add(progress.clamp(0.0, 1.0));
      if (subject is Map && subject['credits'] is num) {
        _remoteCreditsBySubject[normalizedName] =
            (subject['credits'] as num).toInt();
      }
    }
    for (final raw in attemptRows) {
      final row = Map<String, dynamic>.from(raw);
      final score = row['score'];
      final quiz = row['quizzes'];
      final subject = quiz is Map ? quiz['subjects'] : null;
      final name = subject is Map ? subject['name'] as String? : null;
      if (score is! num || name == null || name.trim().isEmpty) continue;
      final normalizedName = name.trim();
      _remoteQuizScoresBySubject
          .putIfAbsent(normalizedName, () => <double>[])
          .add(score.toDouble());
      _remoteQuizAttemptsBySubject.update(
        normalizedName,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
      if (subject is Map && subject['credits'] is num) {
        _remoteCreditsBySubject[normalizedName] =
            (subject['credits'] as num).toInt();
      }
    }
    _remoteLoaded = true;
    _remoteDataError = null;
    notifyListeners();
  }

  void clearRemoteData() {
    _remoteLoaded = false;
    _remoteAverageQuizScore = null;
    _remoteDataError = null;
    _remoteActivitiesByDate.clear();
    _remoteDocumentProgressBySubject.clear();
    _remoteQuizScoresBySubject.clear();
    _remoteQuizAttemptsBySubject.clear();
    _remoteCreditsBySubject.clear();
    _remoteDeadlineCountsBySubject.clear();
    _remoteOverdueDeadlineCount = 0;
    notifyListeners();
  }

  @override
  void dispose() {
    _syncService.removeListener(notifyListeners);
    super.dispose();
  }

  static String _weekdayName(int weekday) => const [
    '',
    'Thứ hai',
    'Thứ ba',
    'Thứ tư',
    'Thứ năm',
    'Thứ sáu',
    'Thứ bảy',
    'Chủ nhật',
  ][weekday];

  static String _formatClock(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

  DateTime _dateKey(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  String _formatTime(int hour, int minute) =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  StudyDayStat dayForDate(DateTime date) {
    for (final day in weekDays) {
      if (_sameDate(day.date, date)) return day;
    }
    for (final day in monthDays) {
      if (_sameDate(day.date, date)) return day;
    }
    return StudyDayStat(date: date, minutes: 0);
  }

  static bool _sameDate(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;
}
