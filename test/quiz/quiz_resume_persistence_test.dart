import 'package:flutter_application_1/features/quiz/data/datasources/quiz_service.dart';
import 'package:flutter_application_1/features/quiz/data/models/quiz_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('restores active quiz state for its owner only', () async {
    SharedPreferences.setMockInitialValues({});
    final originalExams = QuizService.exams;
    final exam = Exam(
      id: 'resume-test-exam',
      subjectId: 'subject-1',
      title: 'Resume test',
      chapterTitle: 'Chapter 1',
      questionCount: 2,
      durationMinutes: 15,
      difficulty: 1,
      questions: [
        for (var index = 0; index < 2; index++)
          Question(
            id: 'q$index',
            examId: 'resume-test-exam',
            topic: 'topic',
            chapterTitle: 'Chapter 1',
            text: 'Question $index',
            options: const ['A', 'B', 'C', 'D'],
            correctIndex: 1,
            explanation: '',
          ),
      ],
    );
    QuizService.exams = [exam];
    var currentUserId = 'user-a';
    final first = QuizService.forTesting(currentUserId: () => currentUserId);
    final sameAccount = QuizService.forTesting(
      currentUserId: () => currentUserId,
    );
    final otherAccount = QuizService.forTesting(currentUserId: () => 'user-b');

    try {
      first.startSession(exam.id);
      first.selectAnswer(2);
      first.goToQuestion(1);
      await first.flushResumePersistence();

      expect(await otherAccount.restoreSessionForCurrentUser(), isFalse);
      expect(await sameAccount.restoreSessionForCurrentUser(), isTrue);
      expect(sameAccount.activeExam?.id, exam.id);
      expect(sameAccount.answers, [2, null]);
      expect(sameAccount.currentQuestionIndex, 1);

      currentUserId = 'user-b';
      final switchedBackToB = QuizService.forTesting(
        currentUserId: () => currentUserId,
      );
      expect(await switchedBackToB.restoreSessionForCurrentUser(), isFalse);
      currentUserId = 'user-a';
      expect(await otherAccount.restoreSessionForCurrentUser(), isFalse);
    } finally {
      first.dispose();
      sameAccount.dispose();
      otherAccount.dispose();
      QuizService.exams = originalExams;
    }
  });
}
