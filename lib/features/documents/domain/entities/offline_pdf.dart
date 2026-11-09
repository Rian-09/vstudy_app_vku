import 'dart:typed_data';

class OfflinePdf {
  const OfflinePdf({this.filePath, this.bytes});

  final String? filePath;
  final Uint8List? bytes;
}
