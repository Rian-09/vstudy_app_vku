import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'document_file_preview_stub.dart'
    if (dart.library.js_interop) 'document_file_preview_web.dart'
    as platform;

Widget buildDocumentFilePreview(
  Uint8List bytes,
  String extension, {
  ValueChanged<int>? onPageCount,
}) => platform.buildDocumentFilePreview(
  bytes,
  extension,
  onPageCount: onPageCount,
);

Widget buildPdfUrlPreview(String url, {required int page}) =>
    platform.buildPdfUrlPreview(url, page: page);
