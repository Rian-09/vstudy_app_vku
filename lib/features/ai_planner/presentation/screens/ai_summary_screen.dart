import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_application_1/features/ai_planner/domain/services/offline_document_summarizer.dart';
import 'package:flutter_application_1/features/documents/presentation/providers/document_providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/core/widgets/auth_widgets.dart';
import 'package:flutter_application_1/features/ai_planner/data/models/ai_models.dart';
import 'package:flutter_application_1/features/ai_planner/presentation/providers/ai_planner_providers.dart';
import 'package:flutter_application_1/features/ai_planner/presentation/widgets/ai_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';

import '../../../progress/data/datasources/study_activity_sync_service.dart';
import '../../../progress/data/models/active_interval_clock.dart';

class AiSummaryScreen extends ConsumerStatefulWidget {
  const AiSummaryScreen({super.key, this.request, this.summaryId})
    : assert(request != null || summaryId != null);
  final AiSummaryRequest? request;
  final String? summaryId;
  @override
  ConsumerState<AiSummaryScreen> createState() => _AiSummaryScreenState();
}

class _AiSummaryScreenState extends ConsumerState<AiSummaryScreen>
    with WidgetsBindingObserver {
  final ActiveIntervalClock _activityClock = ActiveIntervalClock();
  Future<void> _activityWriteQueue = Future<void>.value();
  int _tab = 0;
  bool _isLoading = true;
  String? _error;
  AiSummaryData? _summary;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startActivityInterval();
    _runSummary();
  }

  void _startActivityInterval() {
    if (_activityClock.isRunning) return;
    _activityClock.start(
      DateTime.now(),
      clientEventId: StudyActivitySyncService.newClientEventId(),
    );
  }

  void _closeActivityInterval() {
    final interval = _activityClock.stop(DateTime.now());
    if (interval == null) return;
    _activityWriteQueue = _activityWriteQueue.then((_) async {
      try {
        await StudyActivitySyncService.instance.recordStudyInterval(
          activityType: 'summary',
          startedAt: interval.startedAt,
          endedAt: interval.endedAt,
          clientEventId: interval.clientEventId,
        );
      } catch (error) {
        StudyActivitySyncService.instance.reportLocalError(error);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startActivityInterval();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _closeActivityInterval();
    }
  }

  @override
  void dispose() {
    _closeActivityInterval();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _runSummary() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    if (widget.summaryId case final id?) {
      final result = await ref.read(aiSummaryHistoryUseCaseProvider).call();
      if (!mounted) return;
      result.match(
        (failure) => setState(() {
          _error = failure.message;
          _isLoading = false;
        }),
        (items) => setState(() {
          _summary = items.where((item) => item.summaryId == id).firstOrNull;
          _error = _summary == null ? 'Không tìm thấy bản tóm tắt này.' : null;
          _isLoading = false;
        }),
      );
      return;
    }
    final request = widget.request!;
    if (await _isOffline()) {
      final local = await _summarizeOffline(request);
      if (!mounted) return;
      setState(() {
        _summary = local;
        _error = local == null
            ? 'Không có mạng và chưa tìm thấy nội dung tài liệu đã tải trên máy. Hãy tải tài liệu về trước khi offline.'
            : null;
        _isLoading = false;
      });
      return;
    }
    final result = await ref
        .read(aiSummaryUseCaseProvider)
        .call(
          title: request.title,
          documentId: request.documentId,
          fileName: request.fileName,
          contentType: request.contentType,
          bytes: request.bytes,
          extractedText: request.extractedText,
        );
    if (!mounted) return;
    result.match(
      (failure) async {
        final local = await _summarizeOffline(request);
        if (!mounted) return;
        setState(() {
          _summary = local;
          _error = local == null
              ? '${failure.message}\n\nKhông tìm thấy nội dung tài liệu đã tải để tóm tắt offline.'
              : null;
          _isLoading = false;
        });
      },
      (summary) => setState(() {
        _summary = summary;
        _isLoading = false;
      }),
    );
  }

  Future<bool> _isOffline() async {
    try {
      final states = await Connectivity().checkConnectivity();
      return !states.any((state) => state != ConnectivityResult.none);
    } catch (_) {
      return false;
    }
  }

  Future<AiSummaryData?> _summarizeOffline(AiSummaryRequest request) async {
    try {
      var sourceText = request.extractedText?.trim() ?? '';
      Uint8List? bytes = request.bytes;
      var fileName = request.fileName ?? request.title;
      var contentType = request.contentType;
      if (sourceText.isEmpty && bytes == null && request.documentId != null) {
        final documents = ref.read(documentUseCasesProvider);
        final document = documents.findById(request.documentId!);
        bytes = await documents.getDocumentBytes(request.documentId!);
        if (!fileName.contains('.') && document?.type.isNotEmpty == true) {
          final type = document!.type.toLowerCase();
          fileName =
              '${document.title}.${switch (type) {
                'pdf' => 'pdf',
                'powerpoint' || 'pptx' => 'pptx',
                'word' || 'docx' => 'docx',
                'text' || 'txt' => 'txt',
                _ => type,
              }}';
        }
        contentType ??= switch (document?.type.toLowerCase()) {
          'pdf' => 'application/pdf',
          'png' => 'image/png',
          'jpg' || 'jpeg' => 'image/jpeg',
          _ => null,
        };
      }
      if (sourceText.isEmpty && bytes != null) {
        sourceText = await _extractOfflineText(bytes, fileName, contentType);
      }
      if (sourceText.trim().isEmpty) return null;
      final summary = const OfflineDocumentSummarizer().summarize(sourceText);
      return AiSummaryData(
        title: request.title,
        content:
            '$summary\n\nTóm tắt ngoại tuyến từ nội dung đã lưu trên thiết bị.',
        detailedContent: summary,
        sourceType: 'offline',
        createdAt: DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<String> _extractOfflineText(
    Uint8List bytes,
    String fileName,
    String? contentType,
  ) async {
    final extension = fileName.split('.').last.toLowerCase();
    const plain = {
      'txt',
      'md',
      'markdown',
      'csv',
      'tsv',
      'json',
      'html',
      'htm',
      'xml',
      'yaml',
      'yml',
      'log',
      'sql',
      'java',
      'dart',
      'py',
      'js',
      'ts',
      'css',
      'c',
      'cpp',
      'h',
      'cs',
    };
    if (plain.contains(extension)) {
      return utf8.decode(bytes, allowMalformed: true);
    }
    if (extension == 'docx' || extension == 'pptx') {
      final archive = ZipDecoder().decodeBytes(bytes);
      final files =
          archive.files
              .where(
                (file) =>
                    file.isFile &&
                    (extension == 'docx'
                        ? file.name == 'word/document.xml'
                        : RegExp(r'^ppt/slides/slide\d+\.xml$')
                              .hasMatch(file.name)),
              )
              .toList()
            ..sort((a, b) => a.name.compareTo(b.name));
      return files
          .map(
            (file) =>
                utf8.decode(file.content as List<int>, allowMalformed: true),
          )
          .expand(
            (xml) => RegExp(
              r'<(?:w:t|a:t)[^>]*>(.*?)</(?:w:t|a:t)>',
              dotAll: true,
            ).allMatches(xml).map((match) => match.group(1) ?? ''),
          )
          .join(' ');
    }
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    final temporaryFiles = <File>[];
    try {
      final pages = <Uint8List>[];
      if (extension == 'pdf' || contentType == 'application/pdf') {
        final pdf = await PdfDocument.openData(bytes);
        try {
          for (var index = 1; index <= pdf.pagesCount && index <= 12; index++) {
            final page = await pdf.getPage(index);
            try {
              final image = await page.render(
                width: 900,
                height: (900 * page.height / page.width).roundToDouble(),
                format: PdfPageImageFormat.png,
                backgroundColor: '#FFFFFF',
              );
              if (image != null) pages.add(image.bytes);
            } finally {
              await page.close();
            }
          }
        } finally {
          await pdf.close();
        }
      } else if (contentType?.startsWith('image/') == true ||
          {'png', 'jpg', 'jpeg', 'webp'}.contains(extension)) {
        pages.add(bytes);
      } else {
        throw const FormatException(
          'Định dạng này chưa hỗ trợ tóm tắt offline.',
        );
      }
      final directory = await getTemporaryDirectory();
      final recognized = <String>[];
      for (var index = 0; index < pages.length; index++) {
        final file = File(
          '${directory.path}/vstudy_offline_summary_$index.png',
        );
        temporaryFiles.add(file);
        await file.writeAsBytes(pages[index], flush: true);
        final text = await recognizer.processImage(
          InputImage.fromFilePath(file.path),
        );
        if (text.text.trim().isNotEmpty) recognized.add(text.text.trim());
      }
      return recognized.join('\n');
    } finally {
      await recognizer.close();
      for (final file in temporaryFiles) {
        if (await file.exists()) await file.delete();
      }
    }
  }

  Future<void> _showHistory() async {
    final result = await ref.read(aiSummaryHistoryUseCaseProvider).call();
    if (!mounted) return;
    String? error;
    List<AiSummaryData> history = const [];
    result.match(
      (failure) => error = failure.message,
      (items) => history = items,
    );
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error!)));
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * .7,
        ),
        decoration: const BoxDecoration(
          color: Color(0xFFF8F4EA),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(18),
                child: Text(
                  'Lịch sử tóm tắt',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: aiNavy,
                  ),
                ),
              ),
              Expanded(
                child: history.isEmpty
                    ? const Center(child: Text('Bạn chưa có bản tóm tắt nào.'))
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                        itemCount: history.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final item = history[index];
                          return ListTile(
                            tileColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            title: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              item.content,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () {
                              setState(() {
                                _summary = item;
                                _error = null;
                                _isLoading = false;
                                _tab = 0;
                              });
                              Navigator.of(sheetContext).pop();
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(16),
  }) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xFFE8E2D5)),
      borderRadius: BorderRadius.circular(21),
    ),
    child: child,
  );

  @override
  Widget build(BuildContext context) => AuthBackground(
    child: SafeArea(
      child: Column(
        children: [
          const AiScreenHeader(
            title: 'Tóm tắt tài liệu',
            subtitle: 'Tóm tắt ngắn gọn, dễ hiểu',
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 80),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _card(
                    child: Row(
                      children: [
                        const AiDocFormatIcon(format: 'PDF'),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _summary?.title ??
                                    widget.request?.title ??
                                    'Tóm tắt tài liệu',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: aiNavy,
                                ),
                              ),
                              Text(
                                _summary == null
                                    ? 'Đang tạo tóm tắt từ nội dung thật'
                                    : 'Đã tạo và lưu vào lịch sử',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 10,
                                  color: Color(0xFF8A93AA),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(11),
                  ),
                  const SizedBox(height: 15),
                  SummaryTabs(
                    index: _tab,
                    onChanged: (value) => setState(() => _tab = value),
                  ),
                  const SizedBox(height: 17),
                  if (_isLoading) ...[
                    _card(
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 30),
                        child: Column(
                          children: [
                            CircularProgressIndicator(color: aiNavy),
                            SizedBox(height: 14),
                            Text('AI đang đọc tài liệu và tạo tóm tắt...'),
                          ],
                        ),
                      ),
                    ),
                  ] else if (_error != null) ...[
                    _card(
                      child: Column(
                        children: [
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          TextButton.icon(
                            onPressed: _runSummary,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    ),
                  ] else if (_tab == 0 || _tab == 1) ...[
                    _card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _tab == 0
                                      ? 'Tóm tắt nội dung'
                                      : 'Nội dung chi tiết',
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: aiNavy,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Sao chép',
                                onPressed: _summary == null
                                    ? null
                                    : () async {
                                        final messenger = ScaffoldMessenger.of(
                                          context,
                                        );
                                        await Clipboard.setData(
                                          ClipboardData(
                                            text: _summary!.content,
                                          ),
                                        );
                                        if (mounted) {
                                          messenger.showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Đã sao chép tóm tắt.',
                                              ),
                                            ),
                                          );
                                        }
                                      },
                                icon: const Icon(Icons.copy, size: 18),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SelectableText(
                            _tab == 0
                                ? (_summary?.content ?? '')
                                : (_summary?.detailedContent ?? ''),
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              height: 1.55,
                              color: aiNavy,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    _card(
                      child: _summary?.mindMap == null
                          ? const Text(
                              'Bản tóm tắt cũ chưa có sơ đồ tư duy. Hãy tạo lại để sinh sơ đồ.',
                              textAlign: TextAlign.center,
                            )
                          : _MindMapView(node: _summary!.mindMap!),
                    ),
                  ],
                  if (!_isLoading && _error == null && _summary != null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: _showHistory,
                        icon: const Icon(Icons.history),
                        label: const Text('Lịch sử tóm tắt'),
                      ),
                    ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _MindMapView extends StatelessWidget {
  const _MindMapView({required this.node, this.depth = 0});

  final AiMindMapNode node;
  final int depth;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(left: depth == 0 ? 0 : 14, bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: depth == 0 ? aiNavy : const Color(0xFFEFE8D8),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            node.label,
            style: TextStyle(
              color: depth == 0 ? Colors.white : aiNavy,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (node.children.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final child in node.children)
                  _MindMapView(node: child, depth: depth + 1),
              ],
            ),
          ),
      ],
    ),
  );
}
