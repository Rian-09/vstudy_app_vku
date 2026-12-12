import '../../domain/entities/ocr_deadline_candidate.dart';
import '../../domain/repositories/timetable_ocr_repository.dart';
import '../../domain/services/ocr_deadline_parser.dart';
import '../datasources/timetable_ocr_datasource.dart';

class TimetableOcrRepositoryImpl implements TimetableOcrRepository {
  const TimetableOcrRepositoryImpl(this._dataSource, this._parser);

  final TimetableOcrDataSource _dataSource;
  final OcrDeadlineParser _parser;

  @override
  Future<List<OcrDeadlineCandidate>?> scan(TimetableImageSource source) async {
    final text = await _dataSource.recognize(source);
    if (text == null) return null;
    if (text.trim().isEmpty) return const [];
    return _parser.parse(text);
  }
}
