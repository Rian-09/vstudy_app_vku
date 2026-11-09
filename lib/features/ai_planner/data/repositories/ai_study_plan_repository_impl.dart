import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/ai_study_plan.dart';
import '../../domain/repositories/ai_study_plan_repository.dart';
import '../../domain/services/rule_based_study_planner.dart';
import '../datasources/ai_plan_local_datasource.dart';
import '../datasources/ai_plan_remote_datasource.dart';

class AiStudyPlanRepositoryImpl implements AiStudyPlanRepository {
  const AiStudyPlanRepositoryImpl({
    required this._localDataSource,
    required this._fallbackPlanner,
    this._remoteDataSource,
    this._client,
  });

  final AiPlanLocalDataSource _localDataSource;
  final RuleBasedStudyPlanner _fallbackPlanner;
  final AiPlanRemoteDataSource? _remoteDataSource;
  final SupabaseClient? _client;

  @override
  Future<AiStudyPlanDelivery> generate() async {
    final ownerId = _client?.auth.currentUser?.id ?? 'local';
    try {
      if (_remoteDataSource == null || _client?.auth.currentUser == null) {
        throw Exception('Sign in to generate a personalized AI study plan.');
      }
      final plan = await _remoteDataSource.generate();
      await _localDataSource.savePlan(ownerId, plan);
      return AiStudyPlanDelivery(plan: plan, source: AiStudyPlanSource.remote);
    } on Exception catch (error) {
      final cachedPlan = await _localDataSource.loadLatestPlan(ownerId);
      if (cachedPlan != null) {
        return AiStudyPlanDelivery(
          plan: cachedPlan,
          source: AiStudyPlanSource.cache,
          message:
              'AI không khả dụng (${error.toString()}). Đang hiển thị lộ trình đã lưu.',
        );
      }

      final plan = _fallbackPlanner.generate(
        await _localDataSource.loadInputs(ownerId),
      );
      await _localDataSource.savePlan(ownerId, plan);
      return AiStudyPlanDelivery(
        plan: plan,
        source: AiStudyPlanSource.fallback,
        message:
            'AI không khả dụng (${error.toString()}). Đang dùng lộ trình dự phòng từ dữ liệu đã đồng bộ.',
      );
    }
  }
}
