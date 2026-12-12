import '../entities/ai_study_plan.dart';

abstract interface class AiStudyPlanRepository {
  Future<AiStudyPlanDelivery> generate();
}
