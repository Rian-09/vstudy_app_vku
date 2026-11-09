import '../repositories/quiz_repository.dart';

class LoadPublishedQuizBankUseCase {
  const LoadPublishedQuizBankUseCase(this._repository);

  final QuizRepository _repository;

  Future<void> call() => _repository.loadPublishedBank();
}
