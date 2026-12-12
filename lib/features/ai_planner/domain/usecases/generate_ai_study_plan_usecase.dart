import '../entities/ai_study_plan.dart';
import '../repositories/ai_study_plan_repository.dart';

class GenerateAiStudyPlanUseCase {
  const GenerateAiStudyPlanUseCase(this._repository);

  final AiStudyPlanRepository _repository;

  Future<AiStudyPlanDelivery> call() => _repository.generate();
}
