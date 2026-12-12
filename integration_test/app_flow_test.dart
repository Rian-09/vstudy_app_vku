import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:fpdart/fpdart.dart';

import 'package:flutter_application_1/core/database/app_database.dart';
import 'package:flutter_application_1/core/database/database_provider.dart';
import 'package:flutter_application_1/core/error/failure.dart';
import 'package:flutter_application_1/core/presentation/main_shell.dart';
import 'package:flutter_application_1/features/auth/domain/entities/user_profile.dart';
import 'package:flutter_application_1/features/auth/domain/repositories/auth_repository.dart';
import 'package:flutter_application_1/features/auth/presentation/providers/auth_providers.dart';
import 'package:flutter_application_1/features/auth/presentation/screens/login_screen.dart';
import 'package:flutter_application_1/features/quiz/data/datasources/quiz_service.dart';
import 'package:flutter_application_1/features/quiz/data/models/quiz_models.dart';
import 'package:flutter_application_1/features/quiz/domain/repositories/quiz_repository.dart';
import 'package:flutter_application_1/features/quiz/presentation/providers/quiz_providers.dart';
import 'package:flutter_application_1/features/schedule/domain/entities/schedule_event.dart';
import 'package:flutter_application_1/features/schedule/domain/repositories/schedule_repository.dart';
import 'package:flutter_application_1/features/schedule/presentation/providers/schedule_providers.dart';

class _FakeAuthRepository implements AuthRepository {
  @override
  Future<Result<UserProfile?>> currentUser() async => right(null);

  @override
  Future<Result<UserProfile>> login({
    required String email,
    required String password,
  }) async => right(_profile);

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

class _FakeScheduleRepository implements ScheduleRepository {
  final Map<String, ScheduleEvent> _events = {};

  @override
  Future<List<ScheduleEvent>> getEvents() async => _events.values.toList();

  @override
  Future<ScheduleEvent?> getEventById(String id) async => _events[id];

  @override
  Future<void> addEvent(ScheduleEvent event) async {
    _events[event.id] = event;
  }

  @override
  Future<void> updateEvent(ScheduleEvent event) async {
    _events[event.id] = event;
  }

  @override
  Future<void> deleteEvent(String id) async {
    _events.remove(id);
  }

  @override
  Future<void> updateStatus(String id, ScheduleEventStatus status) async {
    final event = _events[id];
    if (event != null) _events[id] = event.copyWith(status: status);
  }
}

class _FakeQuizRepository implements QuizRepository {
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
  Subject? subjectById(String id) =>
      _firstOrNull(subjects, (item) => item.id == id);
  @override
  Exam? examById(String id) => _firstOrNull(exams, (item) => item.id == id);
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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('login, create a deadline, complete a quiz, and view progress', (
    tester,
  ) async {
    final scheduleRepository = _FakeScheduleRepository();
    final database = AppDatabase(executor: NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
        scheduleRepositoryProvider.overrideWithValue(scheduleRepository),
        quizRepositoryProvider.overrideWithValue(_FakeQuizRepository()),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await database.close();
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: const LoginScreen(),
          routes: {'/home': (_) => const MainShell()},
        ),
      ),
    );
    await tester.enterText(find.byType(TextField).first, 'student@vku.udn.vn');
    await tester.enterText(find.byType(TextField).last, 'test-password');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đăng nhập').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Lịch'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thêm').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).first,
      'Integration deadline',
    );
    await tester.tap(find.text('Deadline'));
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thêm').last);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Integration deadline'), findsOneWidget);

    await tester.tap(find.byTooltip('Quiz'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Triết học').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đề').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đề 1 - Chương 1').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Làm ngay!'));
    await tester.pumpAndSettle();

    for (var index = 0; index < 9; index++) {
      await tester.tap(find.text('Bỏ qua câu này'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Nộp bài'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nộp bài ngay'));
    await tester.pumpAndSettle();
    expect(find.text('Kết Quả Bài Thi'), findsOneWidget);

    await tester.tap(find.byTooltip('Thống kê'));
    await tester.pumpAndSettle();
    expect(find.text('Thống kê'), findsOneWidget);
    expect(find.text('Mục tiêu và chuỗi học'), findsOneWidget);
  });
}

const _profile = UserProfile(
  id: 'integration-user',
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

T? _firstOrNull<T>(Iterable<T> values, bool Function(T) test) {
  for (final value in values) {
    if (test(value)) return value;
  }
  return null;
}
