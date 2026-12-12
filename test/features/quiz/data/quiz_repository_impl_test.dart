import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/database/app_database.dart';
import 'package:flutter_application_1/features/quiz/data/datasources/quiz_local_datasource.dart';
import 'package:flutter_application_1/features/quiz/data/datasources/quiz_service.dart';
import 'package:flutter_application_1/features/quiz/data/models/quiz_models.dart';
import 'package:flutter_application_1/features/quiz/data/repositories/quiz_repository_impl.dart';

void main() {
  late AppDatabase database;
  late QuizLocalDataSource localDataSource;
  late QuizRepositoryImpl repository;
  final service = QuizService.instance;
  late List<Subject> originalSubjects;
  late List<Exam> originalExams;
  late List<QuizResult> originalResults;
  var pendingCount = -1;
  bool? networkStatus;

  setUp(() {
    originalSubjects = List.of(QuizService.subjects);
    originalExams = List.of(QuizService.exams);
    originalResults = List.of(QuizService.recentResults);
    database = AppDatabase(executor: NativeDatabase.memory());
    localDataSource = QuizLocalDataSource(database);
    repository = QuizRepositoryImpl(
      service,
      localDataSource,
      null,
      Connectivity(),
      (value) => networkStatus = value,
      (value) => pendingCount = value,
      (_) {},
    );
    pendingCount = -1;
    networkStatus = true;
  });

  tearDown(() async {
    QuizService.subjects = originalSubjects;
    QuizService.exams = originalExams;
    QuizService.recentResults
      ..clear()
      ..addAll(originalResults);
    await database.close();
  });

  test('cannot submit before an offline quiz session starts', () async {
    await expectLater(repository.submitQuiz(), throwsStateError);
  });

  test(
    'loads an offline published bank and delegates quiz navigation',
    () async {
      await expectLater(repository.loadPublishedBank(), throwsStateError);
      await localDataSource.savePublishedBank(
        subjects: const [_subject],
        exams: [_exam],
      );

      await repository.loadPublishedBank();

      expect(repository.subjects.single.id, _subject.id);
      expect(repository.exams.single.id, _exam.id);
      expect(repository.recentResults, isEmpty);
      expect(repository.examById(_exam.id)?.title, _exam.title);
      expect(repository.examsForSubject(_subject.id).map((exam) => exam.id), [
        _exam.id,
      ]);
      expect(repository.questionsForExam(_exam.id), hasLength(1));
      expect(repository.currentQuestion, isNull);

      repository.startSession(_exam.id);
      expect(repository.activeExam?.id, _exam.id);
      expect(repository.currentQuestionIndex, 0);
      expect(repository.currentQuestion?.id, 'q-1');
      expect(repository.answers, [null]);
      expect(repository.lastResult, isNull);
      repository.selectAnswer(2);
      expect(repository.selectedAnswer, 2);
      expect(repository.checkCurrentAnswer(), isTrue);
      expect(repository.currentQuestionChecked, isTrue);
      expect(repository.nextQuestion(), isFalse);
      repository.goToQuestion(100);
      expect(repository.currentQuestionIndex, 0);
      expect(repository.wrongQuestionsForSubject(_subject.id), isEmpty);
    },
  );

  test(
    'saves attempts locally without queuing unauthenticated syncs',
    () async {
      await localDataSource.savePublishedBank(
        subjects: const [_subject],
        exams: [_exam],
      );
      await repository.loadPublishedBank();
      repository.startSession(_exam.id);
      repository.selectAnswer(0);

      final result = await repository.submitQuiz(
        completedAt: DateTime.utc(2026, 11, 10),
      );

      expect(result.correctCount, 0);
      expect(result.wrongCount, 1);
      expect(repository.lastResult?.attemptId, result.attemptId);
      expect(repository.recentResults.first.attemptId, result.attemptId);
      expect(await localDataSource.loadAttempts('local'), hasLength(1));
      expect(pendingCount, 0);

      await repository.syncPendingAttempts();
      expect(networkStatus, isNull);
    },
  );
}

const _subject = Subject(
  id: 'local-subject',
  name: 'Triết học',
  imageAsset: 'subject.png',
  questionCount: 1,
  examCount: 1,
  rating: 4,
  progress: 0.5,
);

final _exam = Exam(
  id: 'local-quiz',
  subjectId: 'local-subject',
  title: 'Bài kiểm tra offline',
  chapterTitle: 'Chương 1',
  questionCount: 1,
  durationMinutes: 10,
  difficulty: 1,
  questions: [
    Question(
      id: 'q-1',
      examId: 'local-quiz',
      topic: 'Chương 1',
      chapterTitle: 'Chương 1',
      text: 'Chọn đáp án B',
      options: ['A', 'B', 'C', 'D'],
      correctIndex: 2,
      explanation: 'Đáp án C.',
    ),
  ],
);
