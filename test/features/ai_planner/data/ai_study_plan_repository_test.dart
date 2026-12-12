import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/database/app_database.dart';
import 'package:flutter_application_1/features/ai_planner/data/datasources/ai_plan_local_datasource.dart';
import 'package:flutter_application_1/features/ai_planner/data/repositories/ai_study_plan_repository_impl.dart';
import 'package:flutter_application_1/features/ai_planner/domain/entities/ai_study_plan.dart';
import 'package:flutter_application_1/features/ai_planner/domain/services/rule_based_study_planner.dart';

void main() {
  late AppDatabase database;
  late AiPlanLocalDataSource localDataSource;
  late AiStudyPlanRepositoryImpl repository;

  setUp(() {
    database = AppDatabase(executor: NativeDatabase.memory());
    localDataSource = AiPlanLocalDataSource(database);
    repository = AiStudyPlanRepositoryImpl(
      localDataSource: localDataSource,
      fallbackPlanner: const RuleBasedStudyPlanner(),
    );
  });

  tearDown(() async {
    await database.close();
  });

  test(
    'builds and caches a rule-based plan when remote AI is unavailable',
    () async {
      final delivery = await repository.generate();

      expect(delivery.source, AiStudyPlanSource.fallback);
      expect(delivery.message, contains('AI không khả dụng'));
      expect(await localDataSource.loadLatestPlan('local'), isNotNull);
    },
  );

  test('returns the cached plan before generating a fallback', () async {
    final cachedPlan = AiStudyPlan(
      title: 'Cached plan',
      generatedAt: DateTime.utc(2026, 11, 10),
      dailyPlan: const [],
      deadlineAnalysis: const [],
      recommendedQuizzes: const [],
      suitableDocuments: const [],
    );
    await localDataSource.savePlan('local', cachedPlan);

    final delivery = await repository.generate();

    expect(delivery.source, AiStudyPlanSource.cache);
    expect(delivery.plan.title, 'Cached plan');
    expect(delivery.message, contains('lộ trình đã lưu'));
  });
}
