import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/database/app_database.dart';
import 'package:flutter_application_1/features/ai_planner/data/datasources/ai_plan_local_datasource.dart';
import 'package:flutter_application_1/features/ai_planner/domain/entities/ai_study_plan.dart';

void main() {
  late AppDatabase database;
  late AiPlanLocalDataSource dataSource;

  setUp(() {
    database = AppDatabase(executor: NativeDatabase.memory());
    dataSource = AiPlanLocalDataSource(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('caches the latest plan separately for each owner', () async {
    final plan = AiStudyPlan(
      title: 'Lộ trình',
      generatedAt: DateTime.utc(2026, 11, 10),
      dailyPlan: [],
      deadlineAnalysis: [],
      recommendedQuizzes: [],
      suitableDocuments: [],
    );

    await dataSource.savePlan('owner-1', plan);

    expect((await dataSource.loadLatestPlan('owner-1'))?.title, 'Lộ trình');
    expect(await dataSource.loadLatestPlan('owner-2'), isNull);
  });
}
