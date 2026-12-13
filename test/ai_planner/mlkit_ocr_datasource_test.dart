import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/features/ai_planner/data/datasources/mlkit_ocr_datasource.dart';
import 'package:flutter_application_1/features/ai_planner/domain/entities/ocr_schedule_draft.dart';

class _FakeRecognitionEngine implements TimetableTextRecognitionEngine {
  _FakeRecognitionEngine(this.blocks);
  final List<RecognizedTimetableBlock> blocks;
  bool closed = false;

  @override
  Future<List<RecognizedTimetableBlock>> recognize(String imagePath) async =>
      blocks;

  @override
  Future<void> close() async => closed = true;
}

void main() {
  test('keeps OCR block text, reading order, and bounding geometry', () async {
    final engine = _FakeRecognitionEngine(const [
      RecognizedTimetableBlock(
        text: 'HAI',
        left: 12,
        top: 20,
        right: 60,
        bottom: 38,
        readingOrder: 3,
      ),
    ]);
    final source = MlKitOcrDataSource(engine: engine, isWeb: () => false);

    final blocks = await source.recognizeBlocks('timetable.png');

    expect(blocks.single.text, 'HAI');
    expect(blocks.single.readingOrder, 3);
    expect(blocks.single.left, 12);
    expect(blocks.single.bottom, 38);
    await source.dispose();
    expect(engine.closed, isTrue);
  });

  test(
    'web failure is controlled and never invokes native recognition',
    () async {
      final engine = _FakeRecognitionEngine(const []);
      final source = MlKitOcrDataSource(engine: engine, isWeb: () => true);

      await expectLater(
        source.recognizeBlocks('timetable.png'),
        throwsA(
          isA<UnsupportedError>().having(
            (error) => error.message,
            'message',
            contains('Android và iOS'),
          ),
        ),
      );
      expect(engine.closed, isFalse);
    },
  );
}
