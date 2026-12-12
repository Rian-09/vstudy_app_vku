import '../entities/ocr_deadline_candidate.dart';

enum TimetableImageSource { camera, gallery }

abstract interface class TimetableOcrRepository {
  Future<List<OcrDeadlineCandidate>?> scan(TimetableImageSource source);
}
