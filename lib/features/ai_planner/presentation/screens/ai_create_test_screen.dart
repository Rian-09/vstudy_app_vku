import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_application_1/core/widgets/auth_widgets.dart';
import 'package:flutter_application_1/features/ai_planner/data/datasources/ai_remote_datasource.dart';
import 'package:flutter_application_1/features/ai_planner/presentation/widgets/ai_widgets.dart';
import 'package:flutter_application_1/features/documents/data/models/document.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AiCreateTestScreen extends StatefulWidget {
  const AiCreateTestScreen({super.key});
  @override
  State<AiCreateTestScreen> createState() => _AiCreateTestScreenState();
}

class AiPlayArgs {
  const AiPlayArgs({required this.examId, required this.timed});
  final String examId;
  final bool timed;
}

class _AiCreateTestScreenState extends State<AiCreateTestScreen> {
  String _count = '10';
  String _difficulty = 'Vừa';
  final Set<String> _selectedDocuments = {};
  bool _loading = false;
  bool _deviceSource = false;
  Uint8List? _uploadBytes;
  String? _uploadName;
  String? _uploadText;
  String? _uploadMime;
  String? _error;

  Future<void> _pickPdf() async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.any);
      if (!mounted || files.isEmpty) return;
      final file = files.first;
      final bytes = await file.readAsBytes();
      final extension = file.extension?.toLowerCase() ?? '';
      String? text;
      if (const {
        'txt',
        'md',
        'csv',
        'json',
        'html',
        'xml',
      }.contains(extension)) {
        text = utf8.decode(bytes, allowMalformed: true).trim();
      } else if (extension == 'docx' || extension == 'pptx') {
        final archive = ZipDecoder().decodeBytes(bytes);
        final xmlFiles =
            archive.files
                .where(
                  (entry) =>
                      entry.isFile &&
                      (extension == 'docx'
                          ? entry.name == 'word/document.xml'
                          : entry.name.startsWith('ppt/slides/slide') &&
                                entry.name.endsWith('.xml')),
                )
                .toList()
              ..sort((a, b) => a.name.compareTo(b.name));
        text = xmlFiles
            .map(
              (entry) =>
                  utf8.decode(entry.content as List<int>, allowMalformed: true),
            )
            .expand(
              (xml) => RegExp(
                r'<(?:w:t|a:t)[^>]*>(.*?)</(?:w:t|a:t)>',
                dotAll: true,
              ).allMatches(xml).map((m) => m.group(1) ?? ''),
            )
            .join(' ')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
      }
      final mime = switch (extension) {
        'pdf' => 'application/pdf',
        'png' => 'image/png',
        'jpg' || 'jpeg' => 'image/jpeg',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        _ => 'application/octet-stream',
      };
      if (text == null && !mime.startsWith('image/') && extension != 'pdf') {
        throw const FormatException(
          'Hỗ trợ PDF, ảnh, DOCX/PPTX và tệp văn bản phổ biến.',
        );
      }
      if (text != null && text.isEmpty) {
        throw const FormatException('Không trích xuất được văn bản từ tệp.');
      }
      if (bytes.length > 15 * 1024 * 1024) {
        setState(() => _error = 'Tệp vượt quá giới hạn 15 MB.');
        return;
      }
      setState(() {
        _uploadBytes = bytes;
        _uploadName = file.name;
        _uploadText = text?.substring(0, text.length.clamp(0, 100000).toInt());
        _uploadMime = mime;
        _selectedDocuments.clear();
        _error = null;
      });
    } on Object catch (error) {
      if (mounted) setState(() => _error = 'Không đọc được tệp: $error');
    }
  }

  Future<void> _create() async {
    if ((_selectedDocuments.isEmpty && _uploadBytes == null) || _loading) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final selected = _uploadBytes == null
          ? DocumentRepository.instance.savedDocuments.firstWhere(
              (doc) => _selectedDocuments.contains(doc.id),
            )
          : null;
      final draft = await AiRemoteDataSource(Supabase.instance.client)
          .generateQuiz(
            sourceName: selected?.title ?? _uploadName!,
            documentId: selected?.id,
            bytes: _uploadBytes,
            fileName: _uploadName,
            contentType: _uploadMime,
            extractedText: _uploadText,
            questionCount: int.parse(_count),
            difficulty: _difficulty,
          );
      if (!mounted) return;
      await Navigator.of(context)
          .pushNamed<void>('/ai-quiz-draft', arguments: draft);
    } on Object catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final docs = DocumentRepository.instance.savedDocuments;
    return AuthBackground(
      child: SafeArea(
        child: Column(
          children: [
            const AiScreenHeader(
              title: 'Tạo đề ôn',
              subtitle: 'AI soạn đề từ tài liệu bạn chọn',
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 21, 20, 80),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _formCard(
                      title: 'Nguồn tài liệu',
                      child: Column(
                        children: [
                          SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment(
                                value: false,
                                label: Text('Tài liệu hệ thống'),
                              ),
                              ButtonSegment(
                                value: true,
                                label: Text('Từ thiết bị'),
                              ),
                            ],
                            selected: {_deviceSource},
                            onSelectionChanged: (value) => setState(() {
                              _deviceSource = value.first;
                              if (_deviceSource) {
                                _selectedDocuments.clear();
                              } else {
                                _uploadBytes = null;
                                _uploadName = null;
                                _uploadText = null;
                                _uploadMime = null;
                              }
                            }),
                          ),
                          if (!_deviceSource) ...[
                            for (final doc in docs) _sourceTile(doc),
                            if (docs.isEmpty)
                              const Text('Chưa có tài liệu yêu thích.'),
                          ],
                          if (_deviceSource) const SizedBox(height: 8),
                          if (_deviceSource)
                            OutlinedButton.icon(
                              onPressed: _loading ? null : _pickPdf,
                              icon: const Icon(Icons.upload_file),
                              label: Text(
                                _uploadName ?? 'Chọn tệp từ thiết bị',
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    _formCard(
                      title: 'Số câu hỏi',
                      child: OptionChips(
                        items: const ['10', '20', '30', '40'],
                        selected: _count,
                        onSelected: (v) => setState(() => _count = v),
                      ),
                    ),
                    const SizedBox(height: 20),
                    _formCard(
                      title: 'Độ khó',
                      child: OptionChips(
                        items: const ['Dễ', 'Vừa', 'Khó'],
                        selected: _difficulty,
                        onSelected: (v) => setState(() => _difficulty = v),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 20),
              child: PrimaryButton(
                label: _loading ? 'Đang tạo đề...' : 'Tạo đề với AI',
                onPressed:
                    (_selectedDocuments.isEmpty && _uploadBytes == null) ||
                        _loading
                    ? null
                    : _create,
                height: 52,
                borderRadius: 24,
                showArrow: false,
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 10),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _formCard({required String title, required Widget child}) => Container(
    padding: const EdgeInsets.fromLTRB(15, 11, 15, 12),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xFFE7E3D8)),
      borderRadius: BorderRadius.circular(21),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: aiNavy,
          ),
        ),
        const SizedBox(height: 9),
        child,
      ],
    ),
  );

  Widget _sourceTile(StudyDocument doc) {
    final selected = _selectedDocuments.contains(doc.id);
    return InkWell(
      onTap: () => setState(() {
        _uploadBytes = null;
        _uploadName = null;
        _selectedDocuments
          ..clear()
          ..addAll(selected ? const <String>[] : [doc.id]);
      }),
      borderRadius: BorderRadius.circular(13),
      child: Container(
        height: 39,
        margin: const EdgeInsets.only(bottom: 7),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFEFE8D8),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                doc.title
                    .replaceFirst('Slide ', '')
                    .replaceFirst('bài giảng ', ''),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: aiNavy,
                ),
              ),
            ),
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? aiNavy : Colors.white,
                border: Border.all(
                  color: selected ? aiNavy : const Color(0xFFD8D2C4),
                  width: 2,
                ),
              ),
              child: selected
                  ? const Icon(Icons.check, size: 13, color: Colors.white)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
