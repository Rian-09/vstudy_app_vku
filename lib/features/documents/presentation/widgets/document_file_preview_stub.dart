import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';

Widget buildDocumentFilePreview(
  Uint8List bytes,
  String extension, {
  ValueChanged<int>? onPageCount,
}) {
  if (extension == 'docx' || extension == 'pptx') {
    try {
      final archive = ZipDecoder().decodeBytes(bytes);
      final xmlFiles = archive.files.where((file) {
        if (!file.isFile || !file.name.endsWith('.xml')) return false;
        return extension == 'docx'
            ? file.name == 'word/document.xml'
            : RegExp(r'^ppt/slides/slide\d+\.xml$').hasMatch(file.name);
      }).toList()..sort((a, b) => a.name.compareTo(b.name));
      final text = xmlFiles
          .map(
            (file) =>
                utf8.decode(file.content as List<int>, allowMalformed: true),
          )
          .map(_extractOfficeText)
          .where((part) => part.trim().isNotEmpty)
          .join('\n\n');
      if (text.trim().isNotEmpty) {
        onPageCount?.call(xmlFiles.length);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: SelectableText(text, style: const TextStyle(height: 1.6)),
        );
      }
    } catch (_) {
      // Fall through to the unsupported preview message.
    }
  }
  return Center(
    child: Text('Chưa hỗ trợ xem trước $extension trên thiết bị này.'),
  );
}

String _decodeXml(String value) => value
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'");

String _extractOfficeText(String xml) {
  final paragraphs = RegExp(
    r'<w:p\b[^>]*>([\s\S]*?)</w:p>|<a:p\b[^>]*>([\s\S]*?)</a:p>',
  ).allMatches(xml);
  final paragraphTexts = paragraphs
      .map((paragraph) {
        final body = paragraph.group(1) ?? paragraph.group(2) ?? '';
        final runs = RegExp(r'<(?:w:t|a:t)\b[^>]*>([\s\S]*?)</(?:w:t|a:t)>')
            .allMatches(body);
        final raw = runs.isEmpty
            ? body.replaceAll(RegExp(r'<[^>]+>'), ' ')
            : runs.map((run) => run.group(1) ?? '').join();
        return _cleanOfficeText(_decodeXml(raw));
      })
      .where((line) => line.isNotEmpty);
  return paragraphTexts.join('\n');
}

String _cleanOfficeText(String value) => value
    .replaceAll(RegExp(r'<[^>]+>'), ' ')
    .replaceAll(RegExp(r'\b(?:w|a):[\w.-]+="[^"]*"'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

Widget buildPdfUrlPreview(String url, {required int page}) => const Center(
  child: Text('Bản xem trước PDF hiện khả dụng trên Flutter Web.'),
);
