import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/repositories/timetable_ocr_repository.dart';

class TimetableOcrDataSource {
  TimetableOcrDataSource({ImagePicker? imagePicker})
    : _imagePicker = imagePicker ?? ImagePicker();

  final ImagePicker _imagePicker;

  Future<String?> recognize(TimetableImageSource source) async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      throw UnsupportedError(
        'Nhận dạng ảnh hiện chỉ hỗ trợ Android và iOS.',
      );
    }

    final image = await _imagePicker.pickImage(
      source: source == TimetableImageSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      imageQuality: 95,
    );
    if (image == null) return null;

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(
        InputImage.fromFilePath(image.path),
      );
      return result.text;
    } finally {
      await recognizer.close();
    }
  }
}
