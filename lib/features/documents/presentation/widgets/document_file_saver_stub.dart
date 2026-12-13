import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

Future<bool> saveDocumentFile({
  required String fileName,
  required String mimeType,
  required Future<Uint8List> Function() loadBytes,
}) async {
  final bytes = await loadBytes();
  final savedUri = await FilePicker.saveFile(
    fileName: fileName,
    mimeType: mimeType,
    bytes: bytes,
    dialogTitle: 'Chọn nơi lưu tài liệu',
  );
  return savedUri != null;
}
