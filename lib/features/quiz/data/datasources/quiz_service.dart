import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../progress/data/datasources/study_activity_sync_service.dart';
import '../../../progress/data/models/active_interval_clock.dart';
import '../models/quiz_models.dart';

class _QuizActiveInterval {
  _QuizActiveInterval(
    this.startedAt,
    this.endedAt,
    this.clientEventId, {
    required this.attemptId,
    required this.subject,
    this.persisted = false,
  });

  final DateTime startedAt;
  final DateTime endedAt;
  final String clientEventId;
  final String attemptId;
  final String? subject;
  bool persisted;
}

class QuizService extends ChangeNotifier with WidgetsBindingObserver {
  QuizService._({
    String? Function()? currentUserIdProvider,
    Future<SharedPreferences> Function()? preferencesProvider,
  }) : _currentUserIdProvider =
           currentUserIdProvider ??
           (() => Supabase.instance.client.auth.currentUser?.id),
       _preferencesProvider =
           preferencesProvider ?? SharedPreferences.getInstance;

  @visibleForTesting
  factory QuizService.forTesting({
    required String? Function() currentUserId,
    Future<SharedPreferences> Function()? preferencesProvider,
  }) => QuizService._(
    currentUserIdProvider: currentUserId,
    preferencesProvider: preferencesProvider,
  );

  static final QuizService instance = QuizService._();

  String _ownedQuizHeadersKey(String userId) => 'vstudy.quiz.headers.$userId';
  String _ownedQuizContentKey(String userId, String quizId) =>
      'vstudy.quiz.content.$userId.$quizId';
  String _ownedAttemptsKey(String userId, int page) =>
      'vstudy.quiz.attempts.$userId.$page';

  Future<void> _cacheOwnedQuizContent(
    SupabaseClient client,
    String userId,
    List<Map<String, dynamic>> headers,
  ) async {
    final ids = headers.map((row) => row['id'] as String).toList();
    if (ids.isEmpty) return;
    final rows = await client
        .from('quizzes')
        .select(
          'id,title,subject_id,duration_minutes,mode,quiz_questions(id,question_text,explanation,sort_order,quiz_options(option_text,option_index,is_correct))',
        )
        .eq('created_by', userId)
        .inFilter('id', ids);
    final preferences = await _preferencesProvider();
    for (final raw in rows as List) {
      final quiz = Map<String, dynamic>.from(raw);
      await preferences.setString(
        _ownedQuizContentKey(userId, quiz['id'] as String),
        jsonEncode(quiz),
      );
    }
  }

  final String? Function() _currentUserIdProvider;
  final Future<SharedPreferences> Function() _preferencesProvider;
  Future<void> _resumePersistence = Future<void>.value();

  Exam? _activeExam;
  List<int?> _answers = [];
  List<bool> _checkedQuestions = [];
  int _currentQuestionIndex = 0;
  DateTime? _startedAt;
  DateTime? _resumeUpdatedAt;
  final _activeIntervalClock = ActiveIntervalClock();
  Timer? _activeIntervalTimer;
  Future<void> _intervalWriteQueue = Future<void>.value();
  String? _activeAttemptId;
  final List<_QuizActiveInterval> _activeIntervals = [];
  bool _isSubmitted = false;
  bool _isTimed = false;
  QuizResult? _lastResult;
  final Map<String, Map<String, Question>> _savedWrongQuestions = {};

  Exam? get activeExam => _activeExam;

  Future<List<UserQuizRecord>> fetchOwnedQuizzes({
    int page = 0,
    int pageSize = 20,
  }) async {
    final client = Supabase.instance.client;
    if (client.auth.currentUser == null) return const [];
    if (page < 0 || pageSize < 1 || pageSize > 100) {
      throw ArgumentError('Invalid quiz page bounds');
    }
    final userId = client.auth.currentUser!.id;
    try {
      final rows = await client
          .from('quizzes')
          .select(
            'id,title,subject_id,duration_minutes,mode,source_type,source_document_id,review_status,created_at,submitted_at,reviewed_at,rejection_note,subjects(name),quiz_questions(id),source_document:documents!quizzes_source_document_id_fkey(title)',
          )
          .eq('created_by', userId)
          .order('created_at', ascending: false)
          .range(page * pageSize, (page + 1) * pageSize - 1);
      final rawRows = (rows as List)
          .map((row) => Map<String, dynamic>.from(row))
          .toList(growable: false);
      final preferences = await _preferencesProvider();
      await preferences.setString(
        _ownedQuizHeadersKey(userId),
        jsonEncode(rawRows),
      );
      try {
        await _cacheOwnedQuizContent(client, userId, rawRows);
      } catch (_) {
        // Keep the online library usable even if question snapshots cannot be
        // refreshed; a previously cached quiz may still be playable offline.
      }
      return rawRows.map(UserQuizRecord.fromJson).toList(growable: false);
    } catch (_) {
      final preferences = await _preferencesProvider();
      final raw = preferences.getString(_ownedQuizHeadersKey(userId));
      if (raw == null) return const [];
      return (jsonDecode(raw) as List)
          .skip(page * pageSize)
          .take(pageSize)
          .map(
            (row) =>
                UserQuizRecord.fromJson(Map<String, dynamic>.from(row as Map)),
          )
          .toList(growable: false);
    }
  }

  /// Hydrates an owner-visible saved quiz into the existing quiz player cache.
  /// The database remains the source of truth; the in-memory exam is only a
  /// handoff required by the legacy player route.
  Future<Exam> loadOwnedQuizForPractice(String quizId) async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) throw StateError('Bạn cần đăng nhập để mở đề ôn.');
    Map<String, dynamic> quiz;
    try {
      final row = await client
          .from('quizzes')
          .select(
            'id,title,subject_id,duration_minutes,mode,quiz_questions(id,question_text,explanation,sort_order,quiz_options(option_text,option_index,is_correct))',
          )
          .eq('id', quizId)
          .eq('created_by', userId)
          .single();
      quiz = Map<String, dynamic>.from(row);
      final preferences = await _preferencesProvider();
      await preferences.setString(
        _ownedQuizContentKey(userId, quizId),
        jsonEncode(quiz),
      );
    } catch (_) {
      final preferences = await _preferencesProvider();
      final raw = preferences.getString(_ownedQuizContentKey(userId, quizId));
      if (raw == null) {
        throw StateError('Đề này chưa được lưu trên thiết bị để làm offline.');
      }
      quiz = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    }
    final rawQuestions =
        (quiz['quiz_questions'] as List? ?? const [])
            .map((value) => Map<String, dynamic>.from(value as Map))
            .toList()
          ..sort(
            (a, b) =>
                (a['sort_order'] as num).compareTo(b['sort_order'] as num),
          );
    if (rawQuestions.isEmpty) throw StateError('Đề ôn này chưa có câu hỏi.');
    final questions = <Question>[];
    for (var index = 0; index < rawQuestions.length; index++) {
      final question = rawQuestions[index];
      final options =
          (question['quiz_options'] as List? ?? const [])
              .map((value) => Map<String, dynamic>.from(value as Map))
              .toList()
            ..sort(
              (a, b) => (a['option_index'] as num).compareTo(
                b['option_index'] as num,
              ),
            );
      if (options.length != 4 ||
          options.where((option) => option['is_correct'] == true).length != 1) {
        throw StateError(
          'Câu ${index + 1} không có đủ bốn lựa chọn và một đáp án đúng.',
        );
      }
      questions.add(
        Question(
          id: question['id'] as String,
          examId: quizId,
          topic: 'Câu hỏi ${index + 1}',
          chapterTitle: 'Đề của tôi',
          text: question['question_text'] as String,
          options: options
              .map((option) => option['option_text'] as String)
              .toList(growable: false),
          correctIndex: options.indexWhere(
            (option) => option['is_correct'] == true,
          ),
          explanation: question['explanation'] as String? ?? '',
        ),
      );
    }
    final exam = Exam(
      id: quizId,
      subjectId: quiz['subject_id'] as String,
      title: quiz['title'] as String,
      chapterTitle: 'Đề ôn do bạn tạo',
      questionCount: questions.length,
      durationMinutes: (quiz['duration_minutes'] as num).toInt(),
      difficulty: 50,
      mode: quiz['mode'] == 'exam' ? QuizMode.exam : QuizMode.practice,
      questions: questions,
    );
    exams.removeWhere((item) => item.id == quizId);
    exams.add(exam);
    return exam;
  }

  Future<List<UserQuizAttemptRecord>> fetchOwnedAttempts({
    int page = 0,
    int pageSize = 20,
  }) async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return const [];
    if (page < 0 || pageSize < 1 || pageSize > 100) {
      throw ArgumentError('Invalid attempt page bounds');
    }
    try {
      final rows = await client
          .from('quiz_attempts')
          .select(
            'id,quiz_id,score,correct_count,wrong_count,skipped_count,duration_seconds,completed_at,quizzes(title,quiz_questions(id))',
          )
          .eq('owner_id', userId)
          .not('completed_at', 'is', null)
          .order('completed_at', ascending: false)
          .range(page * pageSize, (page + 1) * pageSize - 1);
      final rawRows = (rows as List)
          .map((row) => Map<String, dynamic>.from(row))
          .toList(growable: false);
      final preferences = await _preferencesProvider();
      await preferences.setString(
        _ownedAttemptsKey(userId, page),
        jsonEncode(rawRows),
      );
      for (final row in rawRows) {
        final attemptId = row['id'] as String?;
        if (attemptId == null || row['completed_at'] == null) continue;
        await preferences.setString(
          'vstudy.quiz.result.$userId.$attemptId',
          jsonEncode(row),
        );
      }
      final records = rawRows
          .map(UserQuizAttemptRecord.fromJson)
          .toList(growable: false);
      return (page == 0 ? _mergePendingOwnedAttempts(userId, records) : records)
          .take(pageSize)
          .toList(growable: false);
    } catch (_) {
      final preferences = await _preferencesProvider();
      final raw = preferences.getString(_ownedAttemptsKey(userId, page));
      if (raw == null) return const [];
      final cached = (jsonDecode(raw) as List)
          .map(
            (row) => UserQuizAttemptRecord.fromJson(
              Map<String, dynamic>.from(row as Map),
            ),
          )
          .toList(growable: false);
      return (page == 0 ? _mergePendingOwnedAttempts(userId, cached) : cached)
          .take(pageSize)
          .toList(growable: false);
    }
  }

  List<UserQuizAttemptRecord> _mergePendingOwnedAttempts(
    String userId,
    List<UserQuizAttemptRecord> cached,
  ) {
    final byId = {for (final record in cached) record.id: record};
    for (final payload
        in StudyActivitySyncService.instance.pendingQuizAttempts) {
      if (payload['owner_id'] != userId || payload['completed_at'] == null) {
        continue;
      }
      final attemptId = payload['id'] as String?;
      final quizId = payload['quiz_id'] as String?;
      if (attemptId == null || quizId == null || byId.containsKey(attemptId)) {
        continue;
      }
      final exam = examById(quizId);
      byId[attemptId] = UserQuizAttemptRecord(
        id: attemptId,
        quizId: quizId,
        quizTitle: exam?.title ?? 'Bài quiz đã làm',
        score: (payload['score'] as num?)?.toDouble() ?? 0,
        correctCount: (payload['correct_count'] as num?)?.toInt() ?? 0,
        totalQuestions: exam?.questions.length ?? 0,
        completedAt: DateTime.tryParse(payload['completed_at'] as String),
      );
    }
    final merged = byId.values.toList(growable: false)
      ..sort(
        (a, b) => (b.completedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
            .compareTo(a.completedAt ?? DateTime.fromMillisecondsSinceEpoch(0)),
      );
    return merged;
  }

  Future<QuizResult> fetchOwnedAttemptResult(String attemptId) async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) throw StateError('Bạn cần đăng nhập để xem kết quả.');
    Map<String, dynamic> data;
    try {
      final row = await client
          .from('quiz_attempts')
          .select(
            'quiz_id,score,correct_count,wrong_count,skipped_count,duration_seconds,completed_at,quizzes(quiz_questions(id))',
          )
          .eq('id', attemptId)
          .eq('owner_id', userId)
          .single();
      data = Map<String, dynamic>.from(row);
      final preferences = await _preferencesProvider();
      await preferences.setString(
        'vstudy.quiz.result.$userId.$attemptId',
        jsonEncode(data),
      );
    } catch (_) {
      final preferences = await _preferencesProvider();
      final raw = preferences.getString(
        'vstudy.quiz.result.$userId.$attemptId',
      );
      if (raw != null) {
        data = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      } else {
        final pending = StudyActivitySyncService.instance.pendingQuizAttempts
            .where((item) => item['id'] == attemptId)
            .firstOrNull;
        if (pending == null) {
          throw StateError('Kết quả này chưa được lưu offline.');
        }
        final exam = examById(pending['quiz_id'] as String);
        data = {
          ...pending,
          'quizzes': {
            'quiz_questions': List.filled(exam?.questions.length ?? 0, null),
          },
        };
      }
    }
    final completedAt = DateTime.tryParse(
      data['completed_at'] as String? ?? '',
    );
    if (completedAt == null) {
      throw StateError('Lượt làm này chưa có kết quả hoàn tất.');
    }
    final seconds = (data['duration_seconds'] as num?)?.toInt() ?? 0;
    final quiz = data['quizzes'];
    final questionRows = quiz is Map ? quiz['quiz_questions'] : null;
    final questionCount = questionRows is List ? questionRows.length : 0;
    final score = (data['score'] as num?)?.toDouble() ?? 0;
    final storedCorrectCount = (data['correct_count'] as num?)?.toInt() ?? 0;
    final normalizedPercent = score <= 10 ? score * 10 : score;
    final correctCount =
        storedCorrectCount > 0 || normalizedPercent <= 0 || questionCount == 0
        ? storedCorrectCount
        : (questionCount * normalizedPercent / 100).round();
    return QuizResult(
      examId: data['quiz_id'] as String,
      correctCount: correctCount,
      wrongCount: (data['wrong_count'] as num?)?.toInt() ?? 0,
      skippedCount: (data['skipped_count'] as num?)?.toInt() ?? 0,
      durationMinutes: seconds ~/ 60,
      durationSeconds: seconds,
      score: score,
      completedAt: completedAt,
    );
  }

  Future<String> saveUserQuiz({
    String? quizId,
    required String subjectId,
    required String title,
    required int durationMinutes,
    required QuizMode mode,
    required String sourceType,
    String? sourceDocumentId,
    required List<Map<String, Object?>> questions,
  }) async {
    if (title.trim().isEmpty ||
        durationMinutes <= 0 ||
        questions.isEmpty ||
        questions.length > 100) {
      throw ArgumentError('Invalid quiz draft');
    }
    final id = await Supabase.instance.client.rpc(
      'user_save_quiz',
      params: {
        'p_quiz_id': quizId,
        'p_subject_id': subjectId,
        'p_title': title.trim(),
        'p_description': '',
        'p_duration_minutes': durationMinutes,
        'p_mode': mode == QuizMode.exam ? 'exam' : 'practice',
        'p_source_type': sourceType,
        'p_source_document_id': sourceDocumentId,
        'p_questions': questions,
      },
    );
    return id as String;
  }

  Future<void> submitUserQuiz(String quizId) async {
    await Supabase.instance.client.rpc(
      'user_submit_quiz',
      params: {'p_quiz_id': quizId},
    );
  }

  Future<void> withdrawUserQuiz(String quizId) async {
    await Supabase.instance.client.rpc(
      'user_withdraw_quiz',
      params: {'p_quiz_id': quizId},
    );
  }

  Future<void> deleteUserQuiz(String quizId) async {
    await Supabase.instance.client.rpc(
      'user_delete_quiz',
      params: {'p_quiz_id': quizId},
    );
  }

  int get currentQuestionIndex => _currentQuestionIndex;
  DateTime? get startedAt => _startedAt;
  DateTime? get resumeUpdatedAt => _resumeUpdatedAt;
  bool get isTimed => _isTimed;
  QuizResult? get lastResult => _lastResult;
  List<int?> get answers => List.unmodifiable(_answers);
  List<bool> get checkedQuestions => List.unmodifiable(_checkedQuestions);
  int? get selectedAnswer =>
      _answers.isEmpty ? null : _answers[_currentQuestionIndex];
  bool get currentQuestionChecked =>
      _checkedQuestions.isNotEmpty && _checkedQuestions[_currentQuestionIndex];
  Question? get currentQuestion {
    final exam = _activeExam;
    if (exam == null || exam.questions.isEmpty) return null;
    return exam.questions[_currentQuestionIndex];
  }

  Future<bool> restoreSessionForCurrentUser() async {
    final userId = _currentUserIdProvider();
    if (userId == null || (_activeExam != null && !_isSubmitted)) return false;
    final preferences = await _preferencesProvider();
    final raw = preferences.getString(_resumeKey(userId));
    if (raw == null) return false;
    try {
      final data = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final exam = examById(data['examId'] as String);
      if (exam == null) return false;
      final savedQuestions = (data['questions'] as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList(growable: false);
      if (savedQuestions.length != exam.questions.length) return false;
      if ((data['answers'] as List).length != exam.questions.length ||
          (data['checked'] as List).length != exam.questions.length) {
        return false;
      }
      final questions = [
        for (var index = 0; index < exam.questions.length; index++)
          exam.questions[index].copyWith(
            options: (savedQuestions[index]['options'] as List).cast<String>(),
            correctIndex: savedQuestions[index]['correctIndex'] as int,
            optionOrder: (savedQuestions[index]['optionOrder'] as List)
                .cast<int>(),
          ),
      ];
      _activeExam = exam.copyWith(questions: questions);
      _answers = (data['answers'] as List).cast<int?>();
      _checkedQuestions = (data['checked'] as List).cast<bool>();
      _currentQuestionIndex = (data['currentQuestion'] as num).toInt().clamp(
        0,
        questions.length - 1,
      );
      _startedAt =
          DateTime.tryParse(data['startedAt'] as String? ?? '') ??
          DateTime.now();
      _resumeUpdatedAt =
          DateTime.tryParse(data['updatedAt'] as String? ?? '')?.toLocal() ??
          _startedAt;
      _activeAttemptId = StudyActivitySyncService.newUuid();
      _activeIntervals.clear();
      _isSubmitted = false;
      _isTimed = data['isTimed'] == true;
      _lastResult = null;
      _startActiveInterval();
      WidgetsBinding.instance.addObserver(this);
      notifyListeners();
      return true;
    } catch (_) {
      await preferences.remove(_resumeKey(userId));
      return false;
    }
  }

  Future<void> _persistActiveResume() async {
    final userId = _currentUserIdProvider();
    final exam = _activeExam;
    if (userId == null || exam == null || _isSubmitted) return;
    final preferences = await _preferencesProvider();
    final updatedAt = (_resumeUpdatedAt ?? DateTime.now()).toUtc();
    _resumeUpdatedAt = updatedAt;
    await preferences.setString(
      _resumeKey(userId),
      jsonEncode({
        'examId': exam.id,
        'answers': _answers,
        'checked': _checkedQuestions,
        'currentQuestion': _currentQuestionIndex,
        'startedAt': _startedAt?.toIso8601String(),
        'isTimed': _isTimed,
        'updatedAt': updatedAt.toIso8601String(),
        'questions': [
          for (final question in exam.questions)
            {
              'options': question.options,
              'correctIndex': question.correctIndex,
              'optionOrder': question.optionOrder,
            },
        ],
      }),
    );
  }

  Future<void> _clearActiveResume() async {
    final userId = _currentUserIdProvider();
    if (userId == null) return;
    final preferences = await _preferencesProvider();
    await preferences.remove(_resumeKey(userId));
  }

  String _resumeKey(String userId) => 'vstudy.quiz_resume.$userId';

  Future<void> flushResumePersistence() => _resumePersistence;

  void _queueResumePersistence() {
    _resumeUpdatedAt = DateTime.now();
    _resumePersistence = _resumePersistence.then((_) => _persistActiveResume());
  }

  Future<void> clearInMemorySession() async {
    _closeActiveInterval(persist: true);
    await _intervalWriteQueue;
    _activeExam = null;
    _answers = [];
    _checkedQuestions = [];
    _currentQuestionIndex = 0;
    _startedAt = null;
    _resumeUpdatedAt = null;
    _activeAttemptId = null;
    _activeIntervals.clear();
    _isSubmitted = false;
    _isTimed = false;
    _lastResult = null;
    recentResults.clear();
    _savedWrongQuestions.clear();
    WidgetsBinding.instance.removeObserver(this);
    notifyListeners();
  }

  @override
  void dispose() {
    _closeActiveInterval(persist: false);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  static var subjects = <Subject>[
    Subject(
      id: 'philosophy',
      name: 'Triết học',
      imageAsset: 'assets/images/quiz/subject_philosophy.png',
      questionCount: 120,
      examCount: 8,
      rating: 3.5,
      progress: .33,
    ),
    Subject(
      id: 'law',
      name: 'Pháp luật đại cương',
      imageAsset: 'assets/images/quiz/subject_law.png',
      questionCount: 120,
      examCount: 8,
      rating: 5,
      progress: .72,
    ),
  ];

  static var exams = <Exam>[
    _buildExam(
      id: 'philosophy-exam-1',
      subjectId: 'philosophy',
      title: 'Đề 1 - Chương 1',
      chapterTitle: 'Chương 1 - Lịch sử hình thành và phát triển',
      questionCount: 30,
      durationMinutes: 25,
      difficulty: 60,
      score: 9,
      completed: true,
      topic: 'Triết học Mác-Lênin',
    ),
    _buildExam(
      id: 'philosophy-exam-2',
      subjectId: 'philosophy',
      title: 'Đề 2 - Chương 1',
      chapterTitle: 'Chương 1 - Lịch sử hình thành và phát triển',
      questionCount: 30,
      durationMinutes: 25,
      difficulty: 60,
      score: 8,
      completed: true,
      topic: 'Triết học Mác-Lênin',
    ),
    _buildExam(
      id: 'philosophy-exam-3',
      subjectId: 'philosophy',
      title: 'Đề 2 - Chương 2',
      chapterTitle: 'Chương 2 - Duy vật Biện chứng',
      questionCount: 30,
      durationMinutes: 120,
      difficulty: 120,
      topic: 'Triết học Mác-Lênin',
    ),
    _buildExam(
      id: 'law-exam-1',
      subjectId: 'law',
      title: 'Đề 1 - Chương 1',
      chapterTitle: 'Chương 1 - Những vấn đề cơ bản về nhà nước',
      questionCount: 25,
      durationMinutes: 30,
      difficulty: 75,
      score: 7.5,
      completed: true,
      topic: 'Pháp luật đại cương',
    ),
    _buildExam(
      id: 'law-exam-2',
      subjectId: 'law',
      title: 'Đề 2 - Chương 2',
      chapterTitle: 'Chương 2 - Quy phạm pháp luật',
      questionCount: 30,
      durationMinutes: 35,
      difficulty: 80,
      score: 8.5,
      completed: true,
      topic: 'Pháp luật đại cương',
    ),
    _buildExam(
      id: 'law-exam-3',
      subjectId: 'law',
      title: 'Đề 3 - Chương 3',
      chapterTitle: 'Chương 3 - Quan hệ pháp luật',
      questionCount: 30,
      durationMinutes: 40,
      difficulty: 90,
      topic: 'Pháp luật đại cương',
    ),
  ];

  static final recentResults = <QuizResult>[];

  Future<void> hydrateFromCache() async {
    final userId = _currentUserIdProvider();
    if (userId == null) return;
    final preferences = await _preferencesProvider();
    final raw = preferences.getString('vstudy.quiz.bank.$userId');
    if (raw == null) return;
    try {
      final data = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final cachedSubjects = (data['subjects'] as List)
          .map((item) {
            final row = Map<String, dynamic>.from(item as Map);
            return Subject(
              id: row['id'] as String,
              name: row['name'] as String,
              imageAsset: row['imageAsset'] as String,
              questionCount: row['questionCount'] as int,
              examCount: row['examCount'] as int,
              rating: (row['rating'] as num).toDouble(),
              progress: (row['progress'] as num).toDouble(),
            );
          })
          .toList(growable: false);
      final cachedExams = (data['exams'] as List)
          .map((item) {
            final row = Map<String, dynamic>.from(item as Map);
            final questions = (row['questions'] as List)
                .map((questionItem) {
                  final question = Map<String, dynamic>.from(
                    questionItem as Map,
                  );
                  return Question(
                    id: question['id'] as String,
                    examId: question['examId'] as String,
                    topic: question['topic'] as String,
                    chapterTitle: question['chapterTitle'] as String,
                    text: question['text'] as String,
                    options: (question['options'] as List).cast<String>(),
                    correctIndex: question['correctIndex'] as int,
                    explanation: question['explanation'] as String,
                  );
                })
                .toList(growable: false);
            return Exam(
              id: row['id'] as String,
              subjectId: row['subjectId'] as String,
              title: row['title'] as String,
              chapterTitle: row['chapterTitle'] as String,
              questionCount: row['questionCount'] as int,
              durationMinutes: row['durationMinutes'] as int,
              difficulty: row['difficulty'] as int,
              questions: questions,
              mode: row['mode'] == 'exam' ? QuizMode.exam : QuizMode.practice,
              shuffleOptions: row['shuffleOptions'] as bool? ?? false,
            );
          })
          .toList(growable: false);
      if (cachedSubjects.isNotEmpty && cachedExams.isNotEmpty) {
        subjects = cachedSubjects;
        exams = cachedExams;
        notifyListeners();
      }
    } catch (_) {
      // Retain the bundled bank if the local snapshot is incomplete.
    }
  }

  Future<void> _persistQuizBank(String userId) async {
    final preferences = await _preferencesProvider();
    await preferences.setString(
      'vstudy.quiz.bank.$userId',
      jsonEncode({
        'subjects': subjects
            .map(
              (subject) => {
                'id': subject.id,
                'name': subject.name,
                'imageAsset': subject.imageAsset,
                'questionCount': subject.questionCount,
                'examCount': subject.examCount,
                'rating': subject.rating,
                'progress': subject.progress,
              },
            )
            .toList(growable: false),
        'exams': exams
            .map(
              (exam) => {
                'id': exam.id,
                'subjectId': exam.subjectId,
                'title': exam.title,
                'chapterTitle': exam.chapterTitle,
                'questionCount': exam.questionCount,
                'durationMinutes': exam.durationMinutes,
                'difficulty': exam.difficulty,
                'mode': exam.mode.name,
                'shuffleOptions': exam.shuffleOptions,
                'questions': exam.questions
                    .map(
                      (question) => {
                        'id': question.id,
                        'examId': question.examId,
                        'topic': question.topic,
                        'chapterTitle': question.chapterTitle,
                        'text': question.text,
                        'options': question.options,
                        'correctIndex': question.correctIndex,
                        'explanation': question.explanation,
                      },
                    )
                    .toList(growable: false),
              },
            )
            .toList(growable: false),
      }),
    );
  }

  Future<void> hydrateFromSupabase(SupabaseClient client) async {
    final subjectRows = await client
        .from('subjects')
        .select()
        .eq('is_active', true)
        .order('name');
    final quizRows = await client
        .from('quizzes')
        .select()
        .eq('is_published', true)
        .order('created_at');
    final questionRows = await client
        .from('quiz_questions')
        .select()
        .order('sort_order')
        .order('created_at');
    final optionRows = await client.from('quiz_options').select();

    final optionsByQuestion = <String, List<Map<String, dynamic>>>{};
    for (final raw in optionRows as List) {
      final row = Map<String, dynamic>.from(raw);
      optionsByQuestion
          .putIfAbsent(row['question_id'] as String, () => [])
          .add(row);
    }
    final questionsByQuiz = <String, List<Question>>{};
    for (final raw in questionRows as List) {
      final row = Map<String, dynamic>.from(raw);
      final options = optionsByQuestion[row['id'] as String] ?? const [];
      final orderedOptions = [...options]
        ..sort(
          (first, second) => (first['option_index'] as int).compareTo(
            second['option_index'] as int,
          ),
        );
      if (orderedOptions.length != 4) continue;
      final question = Question(
        id: row['id'] as String,
        examId: row['quiz_id'] as String,
        topic: row['chapter_title'] as String? ?? 'Ôn tập',
        chapterTitle: row['chapter_title'] as String? ?? 'Ôn tập',
        text: row['question_text'] as String,
        options: orderedOptions
            .map((option) => option['option_text'] as String)
            .toList(growable: false),
        correctIndex: orderedOptions.indexWhere(
          (option) => option['is_correct'] == true,
        ),
        explanation: row['explanation'] as String? ?? '',
      );
      questionsByQuiz
          .putIfAbsent(row['quiz_id'] as String, () => [])
          .add(question);
    }

    final quizRowsBySubject = <String, List<Map<String, dynamic>>>{};
    for (final raw in quizRows as List) {
      final row = Map<String, dynamic>.from(raw);
      quizRowsBySubject
          .putIfAbsent(row['subject_id'] as String, () => [])
          .add(row);
    }
    final remoteExams = <Exam>[];
    for (final raw in quizRows as List) {
      final row = Map<String, dynamic>.from(raw);
      final questions = questionsByQuiz[row['id'] as String] ?? const [];
      if (questions.isEmpty) continue;
      remoteExams.add(
        Exam(
          id: row['id'] as String,
          subjectId: row['subject_id'] as String,
          title: row['title'] as String,
          chapterTitle: row['description'] as String? ?? 'Ôn tập',
          questionCount: questions.length,
          durationMinutes: row['duration_minutes'] as int? ?? 30,
          difficulty: 0,
          questions: questions,
          mode: row['mode'] == 'exam' ? QuizMode.exam : QuizMode.practice,
          shuffleOptions: row['shuffle_options'] as bool? ?? false,
        ),
      );
    }
    final remoteSubjects = <Subject>[];
    for (final raw in subjectRows as List) {
      final row = Map<String, dynamic>.from(raw);
      final id = row['id'] as String;
      final subjectExams = quizRowsBySubject[id] ?? const [];
      final questionCount = remoteExams
          .where((exam) => exam.subjectId == id)
          .fold<int>(0, (total, exam) => total + exam.questions.length);
      remoteSubjects.add(
        Subject(
          id: id,
          name: row['name'] as String,
          imageAsset: _subjectImage(row['code'] as String? ?? ''),
          questionCount: questionCount,
          examCount: subjectExams.length,
          rating: 0,
          progress: 0,
        ),
      );
    }
    subjects = remoteSubjects;
    exams = remoteExams;
    final userId = client.auth.currentUser?.id;
    if (userId != null && remoteSubjects.isNotEmpty && remoteExams.isNotEmpty) {
      await _persistQuizBank(userId);
    }
    await _hydrateAttemptHistory(client);
    notifyListeners();
  }

  Future<void> _hydrateAttemptHistory(SupabaseClient client) async {
    final userId = client.auth.currentUser?.id;
    if (userId == null) return;
    final rows = await client
        .from('quiz_attempts')
        .select()
        .eq('owner_id', userId)
        .order('completed_at', ascending: false);
    final attemptRows = (rows as List)
        .map((raw) => Map<String, dynamic>.from(raw))
        .toList(growable: false);
    final attemptIds = attemptRows
        .map((row) => row['id'] as String?)
        .whereType<String>()
        .toList(growable: false);
    final answerRows = attemptIds.isEmpty
        ? const <dynamic>[]
        : await client
              .from('attempt_answers')
              .select(
                'attempt_id, question_id, selected_option_index, is_correct',
              )
              .inFilter('attempt_id', attemptIds);
    final answersByAttempt = <String, Map<String, Map<String, dynamic>>>{};
    for (final raw in answerRows) {
      final answer = Map<String, dynamic>.from(raw);
      answersByAttempt.putIfAbsent(
        answer['attempt_id'] as String,
        () => {},
      )[answer['question_id'] as String] = answer;
    }
    final remoteResults = <QuizResult>[];
    _savedWrongQuestions.clear();
    for (final row in attemptRows) {
      final completedAt = row['completed_at'] as String?;
      if (completedAt == null) continue;
      final examId = row['quiz_id'] as String;
      final exam = examById(examId);
      final score = (row['score'] as num? ?? 0).toDouble();
      final storedCorrectCount = (row['correct_count'] as num?)?.toInt() ?? 0;
      final normalizedPercent = score <= 10 ? score * 10 : score;
      final correctCount =
          storedCorrectCount > 0 || normalizedPercent <= 0 || exam == null
          ? storedCorrectCount
          : (exam.questionCount * normalizedPercent / 100).round();
      final storedAnswers = answersByAttempt[row['id'] as String?] ?? const {};
      final orderedAnswers =
          exam?.questions
              .map((question) => storedAnswers[question.id])
              .toList(growable: false) ??
          const <Map<String, dynamic>?>[];
      final answerIndexes = orderedAnswers
          .map((answer) => (answer?['selected_option_index'] as num?)?.toInt())
          .toList(growable: false);
      if (exam != null) {
        final subjectWrong = _savedWrongQuestions.putIfAbsent(
          exam.subjectId,
          () => <String, Question>{},
        );
        for (var index = 0; index < exam.questions.length; index++) {
          final question = exam.questions[index];
          final answer = answerIndexes[index];
          if (answer != null && answer != question.correctIndex) {
            final previous = subjectWrong[question.id]?.wrongCount ?? 0;
            subjectWrong[question.id] = question.copyWith(
              previousAnswerIndex: answer,
              wrongCount: previous + 1,
            );
          }
        }
      }
      remoteResults.add(
        QuizResult(
          examId: examId,
          correctCount: correctCount,
          wrongCount: (row['wrong_count'] as num?)?.toInt() ?? 0,
          skippedCount: (row['skipped_count'] as num?)?.toInt() ?? 0,
          durationMinutes:
              ((row['duration_seconds'] as num?)?.toInt() ?? 0) ~/ 60,
          durationSeconds: (row['duration_seconds'] as num?)?.toInt() ?? 0,
          score: score,
          completedAt: DateTime.parse(completedAt).toLocal(),
          answers: answerIndexes,
        ),
      );
    }
    recentResults
      ..clear()
      ..addAll(remoteResults);
  }

  static String _subjectImage(String code) => switch (code) {
    'TRIET' => 'assets/images/quiz/subject_philosophy.png',
    'PLDC' => 'assets/images/quiz/subject_law.png',
    _ => 'assets/images/quiz/subject_philosophy.png',
  };

  List<Subject> get allSubjects => subjects;

  List<Exam> examsForSubject(String subjectId) => exams
      .where((exam) => exam.subjectId == subjectId)
      .toList(growable: false);

  Subject? subjectById(String id) {
    for (final subject in subjects) {
      if (subject.id == id) return subject;
    }
    return null;
  }

  Exam? examById(String id) {
    for (final exam in exams) {
      if (exam.id == id) return exam;
    }
    return null;
  }

  List<Question> questionsForExam(String examId) =>
      examById(examId)?.questions ?? const [];

  List<Question> wrongQuestionsForSubject(String subjectId) => exams
      .where((exam) => exam.subjectId == subjectId)
      .expand((exam) => exam.questions)
      .where((question) => question.wasAnsweredIncorrectly)
      .followedBy(_savedWrongQuestions[subjectId]?.values ?? const [])
      .fold<Map<String, Question>>(
        {},
        (questionsById, question) => questionsById..[question.id] = question,
      )
      .values
      .toList(growable: false);

  void startSession(String examId, {bool timed = false}) {
    if (_activeExam != null && !_isSubmitted) {
      _closeActiveInterval(persist: true);
    }
    final exam = examById(examId);
    if (exam == null) throw ArgumentError.value(examId, 'examId');
    final sessionExam = exam.shuffleOptions
        ? exam.copyWith(
            questions: exam.questions
                .map((question) => question.shuffleOptions())
                .toList(growable: false),
          )
        : exam;
    _activeExam = sessionExam;
    _answers = List<int?>.filled(sessionExam.questions.length, null);
    _checkedQuestions = List<bool>.filled(sessionExam.questions.length, false);
    _currentQuestionIndex = 0;
    _startedAt = DateTime.now();
    _activeAttemptId = StudyActivitySyncService.newUuid();
    _activeIntervals.clear();
    _isSubmitted = false;
    _startActiveInterval();
    WidgetsBinding.instance.addObserver(this);
    _isTimed = timed;
    _lastResult = null;
    _queueResumePersistence();
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_activeExam == null || _isSubmitted) return;
    if (state == AppLifecycleState.resumed) {
      _startActiveInterval();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _closeActiveInterval(persist: true);
    }
  }

  void _startActiveInterval() {
    if (_activeIntervalClock.isRunning || _activeAttemptId == null) return;
    _activeIntervalClock.start(
      DateTime.now(),
      clientEventId: StudyActivitySyncService.newClientEventId(),
    );
    _activeIntervalTimer?.cancel();
    _activeIntervalTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _checkpointActiveInterval(),
    );
  }

  void _checkpointActiveInterval() {
    final activeInterval = _activeIntervalClock.checkpoint(DateTime.now());
    final attemptId = _activeAttemptId;
    final exam = _activeExam;
    if (activeInterval == null || attemptId == null || exam == null) return;
    _persistInterval(
      _QuizActiveInterval(
        activeInterval.startedAt,
        activeInterval.endedAt,
        activeInterval.clientEventId,
        attemptId: attemptId,
        subject: exam.subjectId,
        persisted: true,
      ),
    );
  }

  void _closeActiveInterval({required bool persist, DateTime? endedAt}) {
    _activeIntervalTimer?.cancel();
    _activeIntervalTimer = null;
    final activeInterval = _activeIntervalClock.stop(endedAt ?? DateTime.now());
    final attemptId = _activeAttemptId;
    if (activeInterval == null || attemptId == null) return;
    final interval = _QuizActiveInterval(
      activeInterval.startedAt,
      activeInterval.endedAt,
      activeInterval.clientEventId,
      attemptId: attemptId,
      subject: _activeExam?.subjectId,
      persisted: persist,
    );
    _activeIntervals.add(interval);
    if (persist) _persistInterval(interval);
  }

  void closeActiveIntervalForNavigation() {
    if (_activeExam == null || _isSubmitted) return;
    _closeActiveInterval(persist: true);
  }

  void _persistInterval(_QuizActiveInterval interval) {
    final sync = StudyActivitySyncService.instance;
    _intervalWriteQueue = _intervalWriteQueue.then((_) async {
      try {
        await sync.recordStudyInterval(
          activityType: 'quiz',
          startedAt: interval.startedAt,
          endedAt: interval.endedAt,
          queueDependencyId: interval.attemptId,
          clientEventId: interval.clientEventId,
          startSync: false,
          subject: interval.subject,
        );
      } catch (error) {
        sync.reportLocalError(error);
      }
    });
    unawaited(_intervalWriteQueue);
  }

  void selectAnswer(int optionIndex) {
    if (currentQuestionChecked || optionIndex < 0 || optionIndex > 3) return;
    _answers[_currentQuestionIndex] = optionIndex;
    _queueResumePersistence();
    notifyListeners();
  }

  bool checkCurrentAnswer() {
    final question = currentQuestion;
    if (question == null || selectedAnswer == null) return false;
    _checkedQuestions[_currentQuestionIndex] = true;
    _queueResumePersistence();
    notifyListeners();
    return selectedAnswer == question.correctIndex;
  }

  void goToQuestion(int index) {
    if (index < 0 || index >= _answers.length) return;
    _currentQuestionIndex = index;
    _queueResumePersistence();
    notifyListeners();
  }

  bool nextQuestion() {
    if (_currentQuestionIndex >= _answers.length - 1) return false;
    _currentQuestionIndex++;
    _queueResumePersistence();
    notifyListeners();
    return true;
  }

  QuizResult submitQuiz({DateTime? completedAt}) {
    final exam = _activeExam;
    if (exam == null) throw StateError('No active quiz session');
    var correctCount = 0;
    var wrongCount = 0;
    var skippedCount = 0;
    final topicCorrectCounts = <String, int>{};
    final topicTotalCounts = <String, int>{};
    for (var index = 0; index < exam.questions.length; index++) {
      final question = exam.questions[index];
      topicTotalCounts.update(
        question.topic,
        (total) => total + 1,
        ifAbsent: () => 1,
      );
      final answer = _answers[index];
      if (answer == null) {
        skippedCount++;
      } else if (answer == question.correctIndex) {
        correctCount++;
        topicCorrectCounts.update(
          question.topic,
          (total) => total + 1,
          ifAbsent: () => 1,
        );
      } else {
        wrongCount++;
        final subjectId = exam.subjectId;
        final subjectWrong = _savedWrongQuestions.putIfAbsent(
          subjectId,
          () => <String, Question>{},
        );
        final previousWrong = subjectWrong[question.id]?.wrongCount ?? 0;
        subjectWrong[question.id] = question.copyWith(
          previousAnswerIndex: answer,
          wrongCount: previousWrong + 1,
        );
      }
    }
    final endedAt = completedAt ?? DateTime.now();
    _closeActiveInterval(persist: false, endedAt: endedAt);
    final elapsedSeconds = _activeIntervals.fold<int>(
      0,
      (total, interval) =>
          total + interval.endedAt.difference(interval.startedAt).inSeconds,
    );
    final elapsedMinutes = elapsedSeconds ~/ 60;
    final result = QuizResult(
      examId: exam.id,
      correctCount: correctCount,
      wrongCount: wrongCount,
      skippedCount: skippedCount,
      durationMinutes: elapsedMinutes,
      score: exam.questions.isEmpty
          ? 0
          : correctCount / exam.questions.length * 100,
      completedAt: endedAt,
      answers: List.unmodifiable(_answers),
      checkedQuestions: List.unmodifiable(_checkedQuestions),
      durationSeconds: elapsedSeconds,
      topicCorrectCounts: Map.unmodifiable(topicCorrectCounts),
      topicTotalCounts: Map.unmodifiable(topicTotalCounts),
    );
    _lastResult = result;
    recentResults.insert(0, result);
    _isSubmitted = true;
    unawaited(_clearActiveResume());
    unawaited(
      _persistResult(result, exam).catchError((Object error, StackTrace stack) {
        StudyActivitySyncService.instance.reportLocalError(error);
      }),
    );
    notifyListeners();
    return result;
  }

  Future<void> _persistResult(QuizResult result, Exam exam) async {
    await _intervalWriteQueue;
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;

    final attemptId = _activeAttemptId ?? StudyActivitySyncService.newUuid();
    final canPersistAttempt = _isUuid(exam.id);
    final sync = StudyActivitySyncService.instance;
    if (canPersistAttempt) {
      await sync.enqueueQuizAttempt(
        attemptId: attemptId,
        payload: {
          'quiz_id': exam.id,
          'started_at': (_startedAt ?? result.completedAt)
              .toUtc()
              .toIso8601String(),
          'completed_at': result.completedAt.toUtc().toIso8601String(),
          'score': result.score,
          'correct_count': result.correctCount,
          'wrong_count': result.wrongCount,
          'skipped_count': result.skippedCount,
          'duration_seconds': result.durationSeconds,
        },
      );
      final answers = <Map<String, dynamic>>[];
      for (var index = 0; index < exam.questions.length; index++) {
        final answer = index < result.answers.length
            ? result.answers[index]
            : null;
        final selectedOptionIndex = answer == null
            ? null
            : exam.questions[index].optionOrder[answer];
        answers.add({
          'question_id': exam.questions[index].id,
          'selected_option_index': selectedOptionIndex,
          'is_correct': answer == null
              ? null
              : answer == exam.questions[index].correctIndex,
        });
      }
      if (answers.isNotEmpty) {
        await sync.enqueueAttemptAnswers(
          attemptId: attemptId,
          answers: answers,
        );
      }
    }

    for (final interval in _activeIntervals.where(
      (interval) => !interval.persisted || canPersistAttempt,
    )) {
      await sync.recordStudyInterval(
        activityType: 'quiz',
        startedAt: interval.startedAt,
        endedAt: interval.endedAt,
        queueDependencyId: canPersistAttempt ? attemptId : null,
        clientEventId: interval.clientEventId,
        startSync: false,
        quizAttemptId: canPersistAttempt ? attemptId : null,
        subject: exam.subjectId,
      );
      interval.persisted = true;
    }
    unawaited(sync.syncPending());
  }

  static bool _isUuid(String value) => RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
  ).hasMatch(value);

  /// Starts a deterministic mock exam created by the AI assistant.
  /// The generated exam intentionally uses the existing question bank so the
  /// normal quiz, result, review and wrong-question flows remain shared.
  String startAiGeneratedSession({
    String title = 'Đề ôn tập AI',
    int questionCount = 10,
    int difficulty = 60,
  }) {
    final source = examById('philosophy-exam-3') ?? exams.first;
    final id = 'ai-${DateTime.now().microsecondsSinceEpoch}';
    final count = questionCount.clamp(1, 40);
    final questions = List.generate(count, (index) {
      final sourceQuestion = source.questions[index % source.questions.length];
      return sourceQuestion.copyWith(
        id: '$id-q${index + 1}',
        examId: id,
        previousAnswerIndex: null,
        wrongCount: 0,
      );
    });
    final generated = Exam(
      id: id,
      subjectId: source.subjectId,
      title: title,
      chapterTitle: 'Tạo bởi Trợ lý V-Study',
      questionCount: questions.length,
      durationMinutes: source.durationMinutes,
      difficulty: difficulty,
      questions: questions,
    );
    exams.add(generated);
    startSession(id);
    return id;
  }

  String registerAiDraft({
    required String title,
    required String sourceName,
    required List<Question> questions,
  }) {
    if (questions.isEmpty) throw ArgumentError.value(questions, 'questions');
    final id = 'ai-${DateTime.now().microsecondsSinceEpoch}';
    final prepared = List<Question>.generate(
      questions.length,
      (index) => questions[index].copyWith(
        id: '$id-q${index + 1}',
        examId: id,
        previousAnswerIndex: null,
        wrongCount: 0,
      ),
      growable: false,
    );
    exams.add(
      Exam(
        id: id,
        subjectId: 'ai-generated',
        title: title,
        chapterTitle: 'Nguồn: $sourceName',
        questionCount: prepared.length,
        durationMinutes: 30,
        difficulty: 50,
        questions: prepared,
      ),
    );
    return id;
  }

  int get totalQuestionCount =>
      exams.fold(0, (total, exam) => total + exam.questionCount);

  static Exam _buildExam({
    required String id,
    required String subjectId,
    required String title,
    required String chapterTitle,
    required int questionCount,
    required int durationMinutes,
    required int difficulty,
    required String topic,
    double? score,
    bool completed = false,
  }) {
    final seeds = subjectId == 'philosophy'
        ? _philosophyQuestions
        : _lawQuestions;
    final questions = List.generate(10, (index) {
      final seed = seeds[index];
      final previousAnswer = index % 4 == 1 || index % 4 == 3
          ? (seed.correctIndex + 1) % 4
          : null;
      return Question(
        id: '$id-q${index + 1}',
        examId: id,
        topic: switch (index) {
          < 3 => 'Nhận biết',
          < 7 => 'Thông hiểu',
          _ => 'Vận dụng',
        },
        chapterTitle: chapterTitle,
        text: seed.text,
        options: seed.options,
        correctIndex: seed.correctIndex,
        explanation: seed.explanation,
        previousAnswerIndex: previousAnswer,
        wrongCount: previousAnswer == null ? 0 : (index % 3) + 1,
      );
    });
    return Exam(
      id: id,
      subjectId: subjectId,
      title: title,
      chapterTitle: chapterTitle,
      questionCount: questionCount,
      durationMinutes: durationMinutes,
      difficulty: difficulty,
      questions: questions,
      score: score,
      isCompleted: completed,
    );
  }

  static const _philosophyQuestions = <_QuestionSeed>[
    _QuestionSeed(
      'Vấn đề cơ bản của triết học là gì?',
      [
        'Vật chất và ý thức',
        'Cá nhân và xã hội',
        'Tự nhiên và lịch sử',
        'Lý luận và thực tiễn',
      ],
      0,
      'Vấn đề cơ bản của triết học là mối quan hệ giữa vật chất và ý thức.',
    ),
    _QuestionSeed(
      'Theo chủ nghĩa duy vật, yếu tố nào có trước?',
      ['Ý thức', 'Vật chất', 'Tinh thần tuyệt đối', 'Cảm giác'],
      1,
      'Chủ nghĩa duy vật khẳng định vật chất có trước và quyết định ý thức.',
    ),
    _QuestionSeed(
      'Động lực bên trong của sự phát triển là gì?',
      ['Sự phủ định', 'Mâu thuẫn', 'Cân bằng', 'Tách rời'],
      1,
      'Mâu thuẫn là nguồn gốc và động lực bên trong của vận động, phát triển.',
    ),
    _QuestionSeed(
      'Quy luật lượng - chất chỉ ra điều gì?',
      [
        'Cách thức phát triển',
        'Nguồn gốc phát triển',
        'Xu hướng phát triển',
        'Tính ngẫu nhiên',
      ],
      0,
      'Quy luật lượng - chất chỉ ra cách thức vận động và phát triển.',
    ),
    _QuestionSeed(
      'Tiêu chuẩn kiểm nghiệm chân lý là gì?',
      ['Niềm tin', 'Thực tiễn', 'Số đông', 'Trực giác'],
      1,
      'Thực tiễn là tiêu chuẩn kiểm nghiệm chân lý.',
    ),
    _QuestionSeed(
      'Phủ định biện chứng có đặc điểm nào?',
      [
        'Kế thừa yếu tố hợp lý',
        'Xóa bỏ hoàn toàn',
        'Không tạo ra thay đổi',
        'Chỉ lặp lại cái cũ',
      ],
      0,
      'Phủ định biện chứng kế thừa các yếu tố tích cực của sự vật cũ.',
    ),
    _QuestionSeed(
      'Tồn tại xã hội quyết định yếu tố nào?',
      ['Ý thức xã hội', 'Dân số', 'Địa lý', 'Sản phẩm'],
      0,
      'Tồn tại xã hội quyết định ý thức xã hội.',
    ),
    _QuestionSeed(
      'Mối quan hệ giữa lý luận và thực tiễn là gì?',
      [
        'Tách biệt',
        'Thống nhất và tác động qua lại',
        'Đối lập tuyệt đối',
        'Không liên quan',
      ],
      1,
      'Lý luận hình thành từ thực tiễn và quay lại định hướng thực tiễn.',
    ),
    _QuestionSeed(
      'Ai là chủ thể sáng tạo lịch sử xã hội?',
      ['Quần chúng nhân dân', 'Một cá nhân duy nhất', 'Tự nhiên', 'Máy móc'],
      0,
      'Quần chúng nhân dân là chủ thể sáng tạo chân chính của lịch sử.',
    ),
    _QuestionSeed(
      'Quy luật thống nhất và đấu tranh của các mặt đối lập nói về gì?',
      [
        'Nguồn gốc phát triển',
        'Tốc độ phát triển',
        'Hình thức vận động',
        'Kết quả tất yếu',
      ],
      0,
      'Đấu tranh giữa các mặt đối lập là nguồn gốc, động lực phát triển.',
    ),
  ];

  static const _lawQuestions = <_QuestionSeed>[
    _QuestionSeed(
      'Quy phạm pháp luật có đặc điểm nào?',
      [
        'Tính bắt buộc chung',
        'Chỉ áp dụng một lần',
        'Không do nhà nước bảo đảm',
        'Tự nguyện hoàn toàn',
      ],
      0,
      'Quy phạm pháp luật là quy tắc xử sự chung có tính bắt buộc.',
    ),
    _QuestionSeed(
      'Văn bản có hiệu lực pháp lý cao nhất ở Việt Nam là gì?',
      ['Nghị định', 'Hiến pháp', 'Thông tư', 'Quyết định'],
      1,
      'Hiến pháp là đạo luật cơ bản có hiệu lực pháp lý cao nhất.',
    ),
    _QuestionSeed(
      'Năng lực pháp luật của cá nhân bắt đầu khi nào?',
      ['Khi đủ 18 tuổi', 'Khi sinh ra', 'Khi đi làm', 'Khi kết hôn'],
      1,
      'Năng lực pháp luật dân sự của cá nhân có từ khi người đó sinh ra.',
    ),
    _QuestionSeed(
      'Cơ quan nào thực hiện quyền lập hiến, lập pháp?',
      ['Chính phủ', 'Quốc hội', 'Tòa án', 'Ủy ban nhân dân'],
      1,
      'Quốc hội là cơ quan thực hiện quyền lập hiến và lập pháp.',
    ),
    _QuestionSeed(
      'Trách nhiệm pháp lý phát sinh khi nào?',
      [
        'Có hành vi vi phạm pháp luật',
        'Có tranh luận',
        'Có yêu cầu miệng',
        'Có thiệt hại tự nhiên',
      ],
      0,
      'Trách nhiệm pháp lý phát sinh từ hành vi vi phạm pháp luật.',
    ),
    _QuestionSeed(
      'Quan hệ pháp luật gồm những yếu tố nào?',
      [
        'Chủ thể, nội dung, khách thể',
        'Tài sản và thời gian',
        'Luật và án lệ',
        'Quyền và hình phạt',
      ],
      0,
      'Quan hệ pháp luật gồm chủ thể, nội dung và khách thể.',
    ),
    _QuestionSeed(
      'Hành vi nào là vi phạm pháp luật?',
      [
        'Trái pháp luật và có lỗi',
        'Không được yêu thích',
        'Gây tranh cãi',
        'Không có quy định',
      ],
      0,
      'Vi phạm pháp luật là hành vi trái pháp luật, có lỗi và do chủ thể có năng lực thực hiện.',
    ),
    _QuestionSeed(
      'Thời điểm có hiệu lực của văn bản được xác định theo gì?',
      [
        'Ngày ban hành luôn luôn',
        'Quy định trong văn bản',
        'Ngày được phổ biến miệng',
        'Ngày đăng báo bất kỳ',
      ],
      1,
      'Văn bản có hiệu lực theo thời điểm được quy định trong văn bản và pháp luật.',
    ),
    _QuestionSeed(
      'Áp dụng pháp luật là hoạt động của ai?',
      [
        'Cơ quan, người có thẩm quyền',
        'Mọi cá nhân tùy ý',
        'Chỉ doanh nghiệp',
        'Chỉ tổ chức xã hội',
      ],
      0,
      'Áp dụng pháp luật do cơ quan hoặc người có thẩm quyền thực hiện.',
    ),
    _QuestionSeed(
      'Phương pháp điều chỉnh của luật hành chính chủ yếu là gì?',
      [
        'Mệnh lệnh - quyền uy',
        'Thỏa thuận ngang bằng',
        'Tự do định đoạt',
        'Hòa giải tự nguyện',
      ],
      0,
      'Luật hành chính chủ yếu sử dụng phương pháp mệnh lệnh - quyền uy.',
    ),
  ];
}

class _QuestionSeed {
  const _QuestionSeed(
    this.text,
    this.options,
    this.correctIndex,
    this.explanation,
  );

  final String text;
  final List<String> options;
  final int correctIndex;
  final String explanation;
}
