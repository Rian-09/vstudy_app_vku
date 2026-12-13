import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/features/quiz/data/models/quiz_models.dart';
import 'package:flutter_application_1/features/quiz/domain/repositories/quiz_repository.dart';
import 'package:flutter_application_1/features/quiz/domain/usecases/quiz_usecases.dart';

class _FakeQuizRepository implements QuizRepository {
  int? requestedPage;
  String? submittedId;

  @override
  Future<List<UserQuizRecord>> fetchOwnedQuizzes({int page = 0, int pageSize = 20}) async {
    requestedPage = page;
    return const [];
  }

  @override
  Future<void> submitUserQuiz(String quizId) async => submittedId = quizId;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('creator use cases preserve pagination and submit the requested quiz', () async {
    final repository = _FakeQuizRepository();
    final useCases = QuizUseCases(repository);

    expect(await useCases.fetchOwnedQuizzes(page: 3), isEmpty);
    await useCases.submitUserQuiz('quiz-42');

    expect(repository.requestedPage, 3);
    expect(repository.submittedId, 'quiz-42');
  });
}
