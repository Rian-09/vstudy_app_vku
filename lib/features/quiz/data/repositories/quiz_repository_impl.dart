import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/quiz_attempt_sync_payload.dart';
import '../../domain/repositories/quiz_repository.dart';
import '../datasources/quiz_local_datasource.dart';
import '../datasources/quiz_service.dart';
import '../models/quiz_models.dart';

class QuizRepositoryImpl implements QuizRepository {
  QuizRepositoryImpl(
    this._dataSource,
    this._localDataSource,
    this._client,
    this._connectivity,
    this._onNetworkStatusChanged,
    this._onPendingCountChanged,
    this._onSyncErrorChanged,
  );

  final QuizService _dataSource;
  final QuizLocalDataSource _localDataSource;
  final SupabaseClient? _client;
  final Connectivity _connectivity;
  final void Function(bool? isOnline) _onNetworkStatusChanged;
  final void Function(int count) _onPendingCountChanged;
  final void Function(String? message) _onSyncErrorChanged;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  StreamSubscription<AuthState>? _authSubscription;
  Timer? _retryTimer;
  bool _isSyncing = false;
  bool _syncAgain = false;

  void start() {
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      (results) {
        final online = results.any(
          (result) => result != ConnectivityResult.none,
        );
        _onNetworkStatusChanged(online);
        if (online) unawaited(syncPendingAttempts());
      },
      onError: (Object error) => _onSyncErrorChanged(error.toString()),
    );
    _authSubscription = _client?.auth.onAuthStateChange.listen((_) {
      unawaited(syncPendingAttempts());
    });
    unawaited(_refreshPendingCount());
    unawaited(syncPendingAttempts());
  }

  void dispose() {
    _retryTimer?.cancel();
    _connectivitySubscription?.cancel();
    _authSubscription?.cancel();
  }

  @override
  List<Subject> get subjects => _dataSource.allSubjects;

  @override
  List<Exam> get exams => QuizService.exams;

  @override
  List<QuizResult> get recentResults => QuizService.recentResults;

  @override
  Exam? get activeExam => _dataSource.activeExam;

  @override
  int get currentQuestionIndex => _dataSource.currentQuestionIndex;

  @override
  QuizResult? get lastResult => _dataSource.lastResult;

  @override
  List<int?> get answers => _dataSource.answers;

  @override
  int? get selectedAnswer => _dataSource.selectedAnswer;

  @override
  bool get currentQuestionChecked => _dataSource.currentQuestionChecked;

  @override
  Question? get currentQuestion => _dataSource.currentQuestion;

  @override
  Subject? subjectById(String id) => _dataSource.subjectById(id);

  @override
  Exam? examById(String id) => _dataSource.examById(id);

  @override
  List<Exam> examsForSubject(String subjectId) =>
      _dataSource.examsForSubject(subjectId);

  @override
  List<Question> questionsForExam(String examId) =>
      _dataSource.questionsForExam(examId);

  @override
  List<Question> wrongQuestionsForSubject(String subjectId) =>
      _dataSource.wrongQuestionsForSubject(subjectId);

  @override
  Future<void> loadPublishedBank() async {
    final client = _client;
    final ownerId = client?.auth.currentUser?.id ?? 'local';
    if (client == null) {
      final loaded = await _dataSource.hydrateFromCache(
        _localDataSource,
        ownerId: ownerId,
      );
      if (!loaded) {
        throw StateError('No published quiz bank is available offline.');
      }
      return;
    }

    try {
      await _dataSource.hydrateFromSupabase(
        client,
        localDataSource: _localDataSource,
      );
    } on Exception {
      final loaded = await _dataSource.hydrateFromCache(
        _localDataSource,
        ownerId: ownerId,
      );
      if (!loaded) rethrow;
    }
  }

  @override
  void startSession(String examId, {bool timed = false}) =>
      _dataSource.startSession(examId, timed: timed);

  @override
  void selectAnswer(int optionIndex) => _dataSource.selectAnswer(optionIndex);

  @override
  bool checkCurrentAnswer() => _dataSource.checkCurrentAnswer();

  @override
  void goToQuestion(int index) => _dataSource.goToQuestion(index);

  @override
  bool nextQuestion() => _dataSource.nextQuestion();

  @override
  Future<QuizResult> submitQuiz({DateTime? completedAt}) async {
    final exam = _dataSource.activeExam;
    if (exam == null) throw StateError('No active quiz session');
    final startedAt = _dataSource.startedAt ?? DateTime.now();
    final result = _dataSource.submitQuiz(completedAt: completedAt);
    final client = _client;
    final ownerId = client?.auth.currentUser?.id;
    final shouldSync =
        ownerId != null &&
        _isUuid(exam.id) &&
        exam.questions.every((question) => _isUuid(question.id));

    await _localDataSource.saveAttempt(
      ownerId: ownerId ?? 'local',
      result: result,
      exam: exam,
      startedAt: startedAt,
      queueForSync: shouldSync,
    );
    await _refreshPendingCount(ownerId: ownerId);
    if (shouldSync) unawaited(syncPendingAttempts());
    return result;
  }

  Future<void> syncPendingAttempts() async {
    if (_isSyncing) {
      _syncAgain = true;
      return;
    }
    _isSyncing = true;
    final client = _client;
    final ownerId = client?.auth.currentUser?.id;
    try {
      if (client == null || ownerId == null) {
        _onNetworkStatusChanged(null);
        return;
      }

      final connectivity = await _connectivity.checkConnectivity();
      final isOnline = connectivity.any(
        (result) => result != ConnectivityResult.none,
      );
      _onNetworkStatusChanged(isOnline);
      if (!isOnline) {
        await _refreshPendingCount(ownerId: ownerId);
        return;
      }

      final pending = await _localDataSource.pendingAttempts(ownerId);
      var hasFailure = false;
      for (final operation in pending) {
        try {
          final payload = QuizAttemptSyncPayload.fromJson(
            Map<String, dynamic>.from(
              jsonDecode(operation.payloadJson!) as Map,
            ),
          );
          if (payload.ownerId != ownerId) {
            throw const FormatException(
              'Quiz attempt owner does not match the active account.',
            );
          }
          await client.from('quiz_attempts').upsert({
            'id': payload.attemptId,
            'owner_id': ownerId,
            'quiz_id': payload.quizId,
            'started_at': payload.startedAt.toUtc().toIso8601String(),
            'completed_at': payload.completedAt.toUtc().toIso8601String(),
            'score': payload.score,
            'correct_count': payload.correctCount,
            'wrong_count': payload.wrongCount,
            'skipped_count': payload.skippedCount,
            'duration_seconds': payload.durationSeconds,
          }, onConflict: 'id');
          if (payload.answers.isNotEmpty) {
            await client.from('attempt_answers').upsert([
              for (final answer in payload.answers)
                {
                  'attempt_id': payload.attemptId,
                  'question_id': answer.questionId,
                  'selected_option_index': answer.selectedOptionIndex,
                  'is_correct': answer.isCorrect,
                },
            ], onConflict: 'attempt_id,question_id');
          }
          await _localDataSource.markAttemptSynced(
            ownerId: ownerId,
            attemptId: payload.attemptId,
            operationId: operation.id,
          );
        } on Exception catch (error) {
          hasFailure = true;
          await _localDataSource.recordAttemptSyncFailure(operation, error);
          _onSyncErrorChanged(error.toString());
          _scheduleRetry(
            Duration(seconds: 1 << (operation.attempts + 1).clamp(1, 8)),
          );
        }
      }
      await _refreshPendingCount(ownerId: ownerId);
      if (!hasFailure) _onSyncErrorChanged(null);
    } on Exception catch (error) {
      _onSyncErrorChanged(error.toString());
    } finally {
      _isSyncing = false;
      if (_syncAgain) {
        _syncAgain = false;
        unawaited(syncPendingAttempts());
      }
    }
  }

  Future<void> _refreshPendingCount({String? ownerId}) async {
    final resolvedOwner = ownerId ?? _client?.auth.currentUser?.id ?? 'local';
    _onPendingCountChanged(
      await _localDataSource.pendingAttemptCount(resolvedOwner),
    );
  }

  void _scheduleRetry(Duration delay) {
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () => unawaited(syncPendingAttempts()));
  }

  static bool _isUuid(String value) => RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
  ).hasMatch(value);
}
