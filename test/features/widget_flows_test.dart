import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';

import 'package:flutter_application_1/core/error/failure.dart';
import 'package:flutter_application_1/features/auth/domain/entities/user_profile.dart';
import 'package:flutter_application_1/features/auth/domain/repositories/auth_repository.dart';
import 'package:flutter_application_1/features/auth/presentation/providers/auth_providers.dart';
import 'package:flutter_application_1/features/auth/presentation/screens/login_screen.dart';
import 'package:flutter_application_1/core/widgets/auth_widgets.dart';
import 'package:flutter_application_1/features/quiz/data/datasources/quiz_service.dart';
import 'package:flutter_application_1/features/quiz/data/models/quiz_models.dart';
import 'package:flutter_application_1/features/quiz/domain/repositories/quiz_repository.dart';
import 'package:flutter_application_1/features/quiz/presentation/providers/quiz_providers.dart';
import 'package:flutter_application_1/features/quiz/presentation/screens/quiz_play_screen.dart';
import 'package:flutter_application_1/features/quiz/presentation/screens/quiz_result_screen.dart';
import 'package:flutter_application_1/features/schedule/domain/entities/schedule_event.dart';
import 'package:flutter_application_1/features/schedule/domain/repositories/schedule_repository.dart';
import 'package:flutter_application_1/features/schedule/presentation/providers/schedule_providers.dart';
import 'package:flutter_application_1/features/schedule/presentation/screens/calendar_screen.dart';

void main() {
  group('login widget', () {
    testWidgets('accepts a VKU account and navigates after login', (
      tester,
    ) async {
      final repository = _TestAuthRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [authRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            home: const LoginScreen(),
            routes: {'/home': (_) => const Scaffold(body: Text('Signed in'))},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).first,
        'student@vku.udn.vn',
      );
      await tester.pump();
      await tester.enterText(find.byType(TextField).last, 'password');
      await tester.pumpAndSettle();
      expect(
        tester
            .widgetList<TextField>(find.byType(TextField))
            .map((field) => field.controller?.text)
            .toList(),
        ['student@vku.udn.vn', 'password'],
      );
      expect(
        tester.widget<PrimaryButton>(find.byType(PrimaryButton)).onPressed,
        isNotNull,
      );
      await tester.tap(find.byType(PrimaryButton));
      await tester.pumpAndSettle();

      expect(repository.loginAttempts, 1);
      expect(find.text('Signed in'), findsOneWidget);
    });
  });

  testWidgets('deadline calendar displays repository events', (tester) async {
    final startsAt = DateTime.now().add(const Duration(hours: 2));
    final repository = _TestScheduleRepository([
      ScheduleEvent(
        id: 'widget-deadline',
        title: 'Nộp bài tập tuần',
        subject: 'Triết học',
        type: ScheduleEventType.deadline,
        format: ScheduleEventFormat.free,
        startsAt: startsAt,
        endsAt: startsAt.add(const Duration(hours: 1)),
        location: '',
        note: '',
        repeat: '',
        reminder: '',
        checklist: const [],
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [scheduleRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: CalendarScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nộp bài tập tuần'), findsOneWidget);
  });

  group('quiz widgets', () {
    const examId = 'widget-flow-exam';
    final service = QuizService.instance;

    setUp(() {
      QuizService.exams.removeWhere((exam) => exam.id == examId);
      QuizService.exams.add(_widgetExam());
    });

    tearDown(() {
      QuizService.exams.removeWhere((exam) => exam.id == examId);
    });

    testWidgets('quiz taking checks answers and submits the attempt', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            quizRepositoryProvider.overrideWithValue(_TestQuizRepository()),
          ],
          child: const MaterialApp(home: QuizPlayScreen(examId: examId)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Question one'), findsOneWidget);
      await tester.ensureVisible(find.text('Correct answer').first);
      await tester.tap(find.text('Correct answer'));
      await tester.pump();
      expect(service.selectedAnswer, 0);
      await tester.ensureVisible(find.text('Kiểm tra'));
      final checkButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Kiểm tra'),
      );
      expect(checkButton.onPressed, isNotNull);
      checkButton.onPressed!();
      await tester.pumpAndSettle();
      expect(service.currentQuestionChecked, isTrue);
      expect(find.textContaining('Explanation one'), findsOneWidget);

      await tester.tap(find.text('Câu tiếp'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Correct answer').first);
      await tester.tap(find.text('Correct answer'));
      await tester.pump();
      await tester.ensureVisible(find.text('Kiểm tra'));
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Kiểm tra'))
          .onPressed!
          .call();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nộp bài'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Nộp bài ngay'));
      await tester.tap(find.text('Nộp bài ngay'));
      await tester.pumpAndSettle();

      expect(find.text('Kết Quả Bài Thi'), findsOneWidget);
      expect(service.lastResult?.correctCount, 2);
    });

    testWidgets('result screen shows score and answer review entry', (
      tester,
    ) async {
      final result = QuizResult(
        examId: examId,
        correctCount: 1,
        wrongCount: 1,
        skippedCount: 0,
        durationMinutes: 2,
        score: 50,
        completedAt: DateTime(2026, 11, 10),
        answers: const [0, 1],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            quizRepositoryProvider.overrideWithValue(_TestQuizRepository()),
          ],
          child: MaterialApp(home: QuizResultScreen(result: result)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kết Quả Bài Thi'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('Xem đáp án & Lời giải'), findsOneWidget);
    });
  });
}

class _TestAuthRepository implements AuthRepository {
  int loginAttempts = 0;

  static const _profile = UserProfile(
    id: 'widget-test-user',
    fullName: 'VKU Student',
    email: 'student@vku.udn.vn',
    className: '22IT',
    major: 'Công nghệ thông tin',
    birthday: null,
    cohort: 'K22',
    subjects: [],
    avatarUrl: null,
    role: 'STUDENT',
    isLocked: false,
  );

  @override
  Future<Result<UserProfile?>> currentUser() async => right(null);

  @override
  Future<Result<UserProfile>> login({
    required String email,
    required String password,
  }) async {
    loginAttempts++;
    if (email == _profile.email && password == 'password') {
      return right(_profile);
    }
    return left(const AuthFailure('Invalid test credentials'));
  }

  @override
  Future<Result<void>> changePassword(String password) async => right(null);

  @override
  Future<Result<void>> logout() async => right(null);

  @override
  Future<Result<void>> register({
    required String fullName,
    required String email,
    required String password,
  }) async => right(null);

  @override
  Future<Result<void>> sendPasswordReset(String email) async => right(null);

  @override
  Future<Result<UserProfile>> updateProfile(UserProfile profile) async =>
      right(profile);
}

class _TestScheduleRepository implements ScheduleRepository {
  _TestScheduleRepository([List<ScheduleEvent>? events])
    : _events = events ?? [];

  final List<ScheduleEvent> _events;

  @override
  Future<List<ScheduleEvent>> getEvents() async => List.unmodifiable(_events);

  @override
  Future<ScheduleEvent?> getEventById(String id) async {
    for (final event in _events) {
      if (event.id == id) return event;
    }
    return null;
  }

  @override
  Future<void> addEvent(ScheduleEvent event) async => _events.add(event);

  @override
  Future<void> updateEvent(ScheduleEvent event) async {
    final index = _events.indexWhere((item) => item.id == event.id);
    if (index >= 0) _events[index] = event;
  }

  @override
  Future<void> deleteEvent(String id) async =>
      _events.removeWhere((event) => event.id == id);

  @override
  Future<void> updateStatus(String id, ScheduleEventStatus status) async {
    final index = _events.indexWhere((event) => event.id == id);
    if (index >= 0) _events[index] = _events[index].copyWith(status: status);
  }
}

class _TestQuizRepository implements QuizRepository {
  final QuizService _service = QuizService.instance;

  @override
  List<Subject> get subjects => QuizService.subjects;
  @override
  List<Exam> get exams => QuizService.exams;
  @override
  List<QuizResult> get recentResults => QuizService.recentResults;
  @override
  Exam? get activeExam => _service.activeExam;
  @override
  int get currentQuestionIndex => _service.currentQuestionIndex;
  @override
  QuizResult? get lastResult => _service.lastResult;
  @override
  List<int?> get answers => _service.answers;
  @override
  int? get selectedAnswer => _service.selectedAnswer;
  @override
  bool get currentQuestionChecked => _service.currentQuestionChecked;
  @override
  Question? get currentQuestion => _service.currentQuestion;

  @override
  Subject? subjectById(String id) {
    for (final subject in subjects) {
      if (subject.id == id) return subject;
    }
    return null;
  }

  @override
  Exam? examById(String id) {
    for (final exam in exams) {
      if (exam.id == id) return exam;
    }
    return null;
  }

  @override
  List<Exam> examsForSubject(String subjectId) =>
      exams.where((exam) => exam.subjectId == subjectId).toList();

  @override
  List<Question> questionsForExam(String examId) =>
      examById(examId)?.questions ?? const [];

  @override
  List<Question> wrongQuestionsForSubject(String subjectId) =>
      _service.wrongQuestionsForSubject(subjectId);

  @override
  Future<void> loadPublishedBank() async {}

  @override
  void startSession(String examId, {bool timed = false}) =>
      _service.startSession(examId, timed: timed);

  @override
  void selectAnswer(int optionIndex) => _service.selectAnswer(optionIndex);

  @override
  bool checkCurrentAnswer() => _service.checkCurrentAnswer();

  @override
  void goToQuestion(int index) => _service.goToQuestion(index);

  @override
  bool nextQuestion() => _service.nextQuestion();

  @override
  Future<QuizResult> submitQuiz({DateTime? completedAt}) async =>
      _service.submitQuiz(completedAt: completedAt);
}

Exam _widgetExam() => Exam(
  id: 'widget-flow-exam',
  subjectId: 'philosophy',
  title: 'Widget flow exam',
  chapterTitle: 'Widget testing',
  questionCount: 2,
  durationMinutes: 5,
  difficulty: 1,
  questions: [
    Question(
      id: 'widget-question-one',
      examId: 'widget-flow-exam',
      topic: 'Topic',
      chapterTitle: 'Chapter',
      text: 'Question one',
      options: ['Correct answer', 'Wrong one', 'Wrong two', 'Wrong three'],
      correctIndex: 0,
      explanation: 'Explanation one',
    ),
    Question(
      id: 'widget-question-two',
      examId: 'widget-flow-exam',
      topic: 'Topic',
      chapterTitle: 'Chapter',
      text: 'Question two',
      options: ['Correct answer', 'Wrong one', 'Wrong two', 'Wrong three'],
      correctIndex: 0,
      explanation: 'Explanation two',
    ),
  ],
);
