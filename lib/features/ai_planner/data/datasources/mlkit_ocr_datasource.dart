import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../domain/entities/ocr_schedule_draft.dart';

abstract interface class TimetableTextRecognitionEngine {
  Future<List<RecognizedTimetableBlock>> recognize(String imagePath);
  Future<void> close();
}

class MlKitOcrDataSource {
  MlKitOcrDataSource({this.engine, bool Function()? isWeb})
    : _isWeb = isWeb ?? (() => kIsWeb);

  final TimetableTextRecognitionEngine? engine;
  final bool Function() _isWeb;
  TextRecognizer? _recognizer;

  Future<String> recognizeFile(String imagePath) async {
    final blocks = await recognizeBlocks(imagePath);
    return blocks.map((block) => block.text).join('\n').trim();
  }

  Future<List<RecognizedTimetableBlock>> recognizeBlocks(
    String imagePath,
  ) async {
    if (_isWeb()) {
      throw UnsupportedError('OCR ML Kit chỉ hỗ trợ Android và iOS.');
    }
    final injected = engine;
    if (injected != null) return injected.recognize(imagePath);
    final recognizer = _recognizer ??= TextRecognizer(
      script: TextRecognitionScript.latin,
    );
    final inputImage = InputImage.fromFilePath(imagePath);
    final result = await recognizer.processImage(inputImage);
    return [
      for (var index = 0; index < result.blocks.length; index++)
        RecognizedTimetableBlock(
          text: result.blocks[index].text,
          left: result.blocks[index].boundingBox.left,
          top: result.blocks[index].boundingBox.top,
          right: result.blocks[index].boundingBox.right,
          bottom: result.blocks[index].boundingBox.bottom,
          readingOrder: index,
        ),
    ];
  }

  Future<void> dispose() async {
    final injected = engine;
    if (injected != null) {
      await injected.close();
      return;
    }
    await _recognizer?.close();
    _recognizer = null;
  }
}
