import '../entities/ocr_deadline_candidate.dart';
import '../repositories/timetable_ocr_repository.dart';

class ScanTimetableUseCase {
  const ScanTimetableUseCase(this._repository);

  final TimetableOcrRepository _repository;

  Future<List<OcrDeadlineCandidate>?> call(TimetableImageSource source) =>
      _repository.scan(source);
}
