import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/ai_service.dart' as data;
import '../../data/datasources/timetable_ocr_datasource.dart';
import '../../data/repositories/ai_planner_repository_impl.dart';
import '../../data/repositories/timetable_ocr_repository_impl.dart';
import '../../domain/services/ocr_deadline_parser.dart';
import '../../domain/usecases/ai_planner_usecases.dart';
import '../../domain/usecases/scan_timetable_usecase.dart';

final aiPlannerUseCasesProvider = Provider<AiPlannerUseCases>((ref) {
  return AiPlannerUseCases(
    AiPlannerRepositoryImpl(data.AiService.instance),
  );
});

final scanTimetableUseCaseProvider = Provider<ScanTimetableUseCase>((ref) {
  return ScanTimetableUseCase(
    TimetableOcrRepositoryImpl(
      TimetableOcrDataSource(),
      const OcrDeadlineParser(),
    ),
  );
});
