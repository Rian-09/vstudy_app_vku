import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/features/quiz/data/datasources/quiz_service.dart';
import 'package:flutter_application_1/features/quiz/data/models/quiz_models.dart';

void main() {
  const examId = 'grading-unit-test-exam';
  const subjectId = 'grading-unit-test-subject';
  final service = QuizService.instance;

  setUp(() {
    QuizService.exams.removeWhere((exam) => exam.id == examId);
    QuizService.exams.add(_exam());
  });

  tearDown(() {
    QuizService.exams.removeWhere((exam) => exam.id == examId);
    QuizService.recentResults.removeWhere((result) => result.examId == examId);
  });

  test('grades correct, incorrect, and skipped answers with topic totals', () {
    service.startSession(examId);
    service.selectAnswer(1);
    service.nextQuestion();
    service.selectAnswer(0);
    service.nextQuestion();

    final result = service.submitQuiz(completedAt: DateTime(2026, 11, 10));

    expect(result.correctCount, 1);
    expect(result.wrongCount, 1);
    expect(result.skippedCount, 1);
    expect(result.score, closeTo(100 / 3, 0.001));
    expect(result.answers, [1, 0, null]);
    expect(result.topicCorrectCounts, {'Topic A': 1});
    expect(result.topicTotalCounts, {'Topic A': 2, 'Topic B': 1});
    expect(service.wrongQuestionsForSubject(subjectId), hasLength(1));
  });

  test('assigns zero percent when every question is skipped', () {
    service.startSession(examId);

    final result = service.submitQuiz(completedAt: DateTime(2026, 11, 10));

    expect(result.correctCount, 0);
    expect(result.wrongCount, 0);
    expect(result.skippedCount, 3);
    expect(result.score, 0);
  });

  test('ignores invalid selections and question navigation boundaries', () {
    service.startSession(examId);

    expect(service.currentQuestionIndex, 0);
    service.selectAnswer(-1);
    service.selectAnswer(4);
    expect(service.selectedAnswer, isNull);
    expect(service.checkCurrentAnswer(), isFalse);
    expect(service.nextQuestion(), isTrue);
    expect(service.currentQuestionIndex, 1);
    service.goToQuestion(20);
    expect(service.currentQuestionIndex, 1);
    service.goToQuestion(0);
    service.selectAnswer(1);
    expect(service.checkCurrentAnswer(), isTrue);
    service.selectAnswer(0);
    expect(service.selectedAnswer, 1);
  });

  test('creates an AI practice exam from the existing question bank', () {
    final generatedId = service.startAiGeneratedSession(
      title: 'AI unit test',
      questionCount: 3,
      difficulty: 40,
    );
    addTearDown(() {
      QuizService.exams.removeWhere((exam) => exam.id == generatedId);
    });

    expect(service.activeExam?.id, generatedId);
    expect(service.activeExam?.title, 'AI unit test');
    expect(service.activeExam?.questions, hasLength(3));
    expect(service.activeExam?.questions.first.examId, generatedId);
    expect(service.currentQuestionIndex, 0);
  });
}

Exam _exam() => Exam(
  id: 'grading-unit-test-exam',
  subjectId: 'grading-unit-test-subject',
  title: 'Unit test exam',
  chapterTitle: 'Unit testing',
  questionCount: 3,
  durationMinutes: 10,
  difficulty: 1,
  questions: [
    Question(
      id: 'grading-question-1',
      examId: 'grading-unit-test-exam',
      topic: 'Topic A',
      chapterTitle: 'Chapter A',
      text: 'Question 1',
      options: ['A', 'B', 'C', 'D'],
      correctIndex: 1,
      explanation: '',
    ),
    Question(
      id: 'grading-question-2',
      examId: 'grading-unit-test-exam',
      topic: 'Topic A',
      chapterTitle: 'Chapter A',
      text: 'Question 2',
      options: ['A', 'B', 'C', 'D'],
      correctIndex: 1,
      explanation: '',
    ),
    Question(
      id: 'grading-question-3',
      examId: 'grading-unit-test-exam',
      topic: 'Topic B',
      chapterTitle: 'Chapter B',
      text: 'Question 3',
      options: ['A', 'B', 'C', 'D'],
      correctIndex: 2,
      explanation: '',
    ),
  ],
);
