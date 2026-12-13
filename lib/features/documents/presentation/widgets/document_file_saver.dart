import 'dart:typed_data';

import 'document_file_saver_stub.dart'
    if (dart.library.js_interop) 'document_file_saver_web.dart'
    as platform;

Future<bool> saveDocumentFile({
  required String fileName,
  required String mimeType,
  required Future<Uint8List> Function() loadBytes,
}) => platform.saveDocumentFile(
  fileName: fileName,
  mimeType: mimeType,
  loadBytes: loadBytes,
);
