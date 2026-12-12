
import 'package:flutter_application_1/core/database/database_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/datasources/ai_answer_cache.dart';
import '../../data/datasources/ai_remote_datasource.dart';
import '../../data/datasources/ai_service.dart' as data;
import '../../data/datasources/ai_plan_local_datasource.dart';
import '../../data/datasources/ai_plan_remote_datasource.dart';
import '../../data/repositories/ai_study_plan_repository_impl.dart';
import '../../data/datasources/timetable_ocr_datasource.dart';
import '../../data/repositories/ai_planner_repository_impl.dart';
import '../../data/repositories/timetable_ocr_repository_impl.dart';
import '../../domain/services/ocr_deadline_parser.dart';
import '../../domain/services/rule_based_study_planner.dart';
import '../../domain/usecases/generate_ai_study_plan_usecase.dart';
import '../../domain/usecases/ai_planner_usecases.dart';
import '../../domain/usecases/scan_timetable_usecase.dart';

final aiPlannerUseCasesProvider = Provider<AiPlannerUseCases>((ref) {
  return AiPlannerUseCases(AiPlannerRepositoryImpl(data.AiService.instance));
});

final askAiUseCaseProvider = Provider<AskAiUseCase>((ref) {
  final repository = AiPlannerRepositoryImpl(
    data.AiService.instance,
    remoteDataSource: AiRemoteDataSource(Supabase.instance.client),
    cache: AiAnswerCache(),
  );
  return AskAiUseCase(repository);
});

final aiSummaryUseCaseProvider = Provider<AiSummaryUseCase>((ref) {
  final repository = AiPlannerRepositoryImpl(
    data.AiService.instance,
    remoteDataSource: AiRemoteDataSource(Supabase.instance.client),
  );
  return AiSummaryUseCase(repository);
});

final aiSummaryHistoryUseCaseProvider = Provider<AiSummaryHistoryUseCase>((
  ref,
) {
  final repository = AiPlannerRepositoryImpl(
    data.AiService.instance,
    remoteDataSource: AiRemoteDataSource(Supabase.instance.client),
  );
  return AiSummaryHistoryUseCase(repository);
});

final scanTimetableUseCaseProvider = Provider<ScanTimetableUseCase>((ref) {
  return ScanTimetableUseCase(
    TimetableOcrRepositoryImpl(
      TimetableOcrDataSource(),
      const OcrDeadlineParser(),
    ),
  );
});

final generateAiStudyPlanUseCaseProvider =
    Provider<GenerateAiStudyPlanUseCase>((ref) {
      const url = String.fromEnvironment('SUPABASE_URL');
      const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
      final client = url.isNotEmpty && anonKey.isNotEmpty
          ? Supabase.instance.client
          : null;
      return GenerateAiStudyPlanUseCase(
        AiStudyPlanRepositoryImpl(
          localDataSource: AiPlanLocalDataSource(
            ref.watch(appDatabaseProvider),
          ),
          fallbackPlanner: const RuleBasedStudyPlanner(),
          remoteDataSource: client == null
              ? null
              : AiPlanRemoteDataSource(client),
          client: client,
        ),
      );
    });
