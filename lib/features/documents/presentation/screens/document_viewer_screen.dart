import 'dart:async';
import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_application_1/core/presentation/app_route_observer.dart';
import 'package:flutter_application_1/core/theme/auth_theme.dart';
import 'package:flutter_application_1/core/widgets/auth_widgets.dart';
import 'package:flutter_application_1/features/ai_planner/data/models/ai_models.dart';
import 'package:flutter_application_1/features/documents/data/models/document.dart';
import 'package:flutter_application_1/features/documents/domain/usecases/document_usecases.dart';
import 'package:flutter_application_1/features/documents/presentation/providers/document_providers.dart';
import 'package:flutter_application_1/features/documents/presentation/widgets/document_widgets.dart';
import 'package:flutter_application_1/features/progress/data/datasources/study_activity_sync_service.dart';
import 'package:flutter_application_1/features/progress/data/models/active_interval_clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfx/pdfx.dart';

import '../widgets/document_file_preview.dart';
import '../widgets/document_file_saver.dart';

const _viewerWarmText = Color(0xFF554336);

class _PreviewDocument {
  const _PreviewDocument({this.bytes, this.url, required this.extension});

  final Uint8List? bytes;
  final String? url;
  final String extension;
}

class DocumentViewerScreen extends ConsumerStatefulWidget {
  const DocumentViewerScreen({
    super.key,
    required this.documentId,
    this.loadSavedPage,
  });

  final String documentId;
  @visibleForTesting
  final Future<int?> Function(String documentId)? loadSavedPage;

  @override
  ConsumerState<DocumentViewerScreen> createState() =>
      _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends ConsumerState<DocumentViewerScreen>
    with WidgetsBindingObserver, RouteAware {
  int _currentPage = 0;
  int _initialPage = 1;
  bool _showAiHint = true;
  bool _hasReadPage = false;
  final _activeIntervalClock = ActiveIntervalClock();
  Timer? _activeIntervalTimer;
  Future<void> _readingWriteQueue = Future<void>.value();
  late final DocumentUseCases _documentUseCases;
  PdfControllerPinch? _pdfController;
  late final Future<_PreviewDocument?> _previewDocumentFuture;
  ModalRoute<dynamic>? _subscribedRoute;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _documentUseCases = ref.read(documentUseCasesProvider);
    _previewDocumentFuture = _loadPreviewDocument();
    final document = _documentOrNull;
    if (document != null &&
        document.pages == 0 &&
        _extensionFor(document) == 'pdf') {
      unawaited(_resolvePageCount(document.id));
    }
  }

  Future<void> _resolvePageCount(String documentId) async {
    try {
      final bytes = await _documentUseCases.getDocumentBytes(documentId);
      if (bytes == null || bytes.isEmpty) return;
      final pdf = await PdfDocument.openData(bytes);
      final pageCount = pdf.pagesCount;
      await pdf.close();
      if (pageCount > 0) {
        await _documentUseCases.updateDocumentPageCount(documentId, pageCount);
        if (mounted) setState(() {});
      }
    } catch (_) {
      // Keep the page count unknown if the document cannot be parsed here.
    }
  }

  Future<_PreviewDocument?> _loadPreviewDocument() async {
    await _restoreSavedPage();
    final document = _documentUseCases.findById(widget.documentId);
    if (document == null || !document.isAvailable) return null;
    final extension = _extensionFor(document);
    if (extension == 'pdf') {
      if (kIsWeb) {
        final url = await _documentUseCases.getSignedUrl(widget.documentId);
        return _PreviewDocument(extension: extension, url: url);
      }
      final bytes = await _documentUseCases.getDocumentBytes(widget.documentId);
      if (bytes == null || bytes.isEmpty) return null;
      return _PreviewDocument(extension: extension, bytes: bytes);
    }
    final bytes = await _documentUseCases.getDocumentBytes(widget.documentId);
    if (bytes == null || bytes.isEmpty) return null;
    return _PreviewDocument(extension: extension, bytes: bytes);
  }

  Future<void> _restoreSavedPage() async {
    try {
      final savedPage =
          await (widget.loadSavedPage?.call(widget.documentId) ??
              _documentUseCases.getSavedReadingPage(widget.documentId));
      if (!mounted || savedPage == null || savedPage < 1) return;
      final totalPages = _documentOrNull?.pages ?? 0;
      final validPage = totalPages > 0 && savedPage > totalPages
          ? totalPages
          : savedPage;
      setState(() {
        _initialPage = validPage;
        _currentPage = validPage - 1;
      });
    } catch (_) {
      // A missing or temporarily unavailable progress row starts at page one.
    }
  }

  StudyDocument? get _documentOrNull =>
      ref.read(documentUseCasesProvider).findById(widget.documentId);

  StudyDocument get _document {
    final document = _documentOrNull;
    if (document == null || !document.isAvailable) {
      throw StateError('Tài liệu không còn khả dụng.');
    }
    return document;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null && route != _subscribedRoute) {
      if (_subscribedRoute != null) {
        appRouteObserver.unsubscribe(this);
      }
      _subscribedRoute = route;
      appRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPushNext() => _closeActiveInterval();

  @override
  void didPopNext() => _startActiveInterval();

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    _closeActiveInterval();
    final controller = _pdfController;
    _pdfController = null;
    if (controller != null) scheduleMicrotask(controller.dispose);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startActiveInterval();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _closeActiveInterval();
    }
  }

  void _startActiveInterval() {
    if (!_hasReadPage ||
        _activeIntervalClock.isRunning ||
        _subscribedRoute?.isCurrent == false) {
      return;
    }
    _activeIntervalClock.start(
      DateTime.now(),
      clientEventId: StudyActivitySyncService.newClientEventId(),
    );
    _activeIntervalTimer?.cancel();
    _activeIntervalTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _checkpointReadingInterval(),
    );
  }

  void _closeActiveInterval() {
    _activeIntervalTimer?.cancel();
    _activeIntervalTimer = null;
    if (!_hasReadPage) return;
    final interval = _activeIntervalClock.stop(DateTime.now());
    if (interval == null) return;
    unawaited(
      _recordReadingInterval(
        interval.clientEventId,
        interval.startedAt,
        interval.endedAt,
      ),
    );
  }

  void _checkpointReadingInterval() {
    final interval = _activeIntervalClock.checkpoint(DateTime.now());
    if (interval == null) return;
    unawaited(
      _recordReadingInterval(
        interval.clientEventId,
        interval.startedAt,
        interval.endedAt,
        startSync: false,
      ),
    );
  }

  Future<void> _recordReadingInterval(
    String clientEventId,
    DateTime startedAt,
    DateTime endedAt, {
    bool startSync = true,
  }) {
    _readingWriteQueue = _readingWriteQueue.then((_) async {
      try {
        await _documentUseCases.recordReadingSession(
          documentId: widget.documentId,
          startedAt: startedAt,
          endedAt: endedAt,
          clientEventId: clientEventId,
          startSync: startSync,
        );
      } catch (error, stackTrace) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            context: ErrorDescription(
              'while saving an offline reading interval',
            ),
          ),
        );
      }
    });
    return _readingWriteQueue;
  }

  String _extensionFor(StudyDocument document) {
    final type = document.type.trim().toLowerCase();
    final path = document.filePath?.split('?').first ?? '';
    final pathExtension = path.contains('.')
        ? path.split('.').last.toLowerCase()
        : '';
    if (const ['pdf', 'docx', 'pptx', 'txt'].contains(type)) return type;
    if (type.contains('pdf')) return 'pdf';
    if (type.contains('wordprocessingml') || type.contains('msword')) {
      return 'docx';
    }
    if (type.contains('presentationml') || type.contains('powerpoint')) {
      return 'pptx';
    }
    if (type.contains('text/plain')) return 'txt';
    if (const ['pdf', 'docx', 'pptx', 'txt'].contains(pathExtension)) {
      return pathExtension;
    }
    return type;
  }

  Widget _buildDocumentPreview() {
    return FutureBuilder<_PreviewDocument?>(
      future: _previewDocumentFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final preview = snapshot.data;
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'Không mở được tệp: ${snapshot.error}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: _viewerWarmText),
              ),
            ),
          );
        }
        if (preview == null) {
          return Center(
            child: Text(
              _documentOrNull?.isDownloaded == true
                  ? 'Không mở được bản tài liệu đã lưu trên thiết bị.'
                  : 'Tài liệu chưa được tải về để xem offline. Kết nối mạng để mở, rồi chọn Tải xuống để lần sau đọc không cần mạng.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _viewerWarmText),
            ),
          );
        }
        // Start timing after any supported document has loaded; DOCX/PPTX
        // previews do not emit the PDF page-change callback below.
        _hasReadPage = true;
        _startActiveInterval();
        if (preview.extension == 'pdf' && preview.url != null) {
          return buildPdfUrlPreview(preview.url!, page: _initialPage);
        }
        final bytes = preview.bytes;
        if (bytes == null || bytes.isEmpty) {
          return const Center(child: Text('Tệp không có nội dung để xem.'));
        }
        if (preview.extension == 'txt') {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: SelectableText(
              utf8.decode(bytes, allowMalformed: true),
              style: const TextStyle(height: 1.6, color: Color(0xFF20283B)),
            ),
          );
        }
        if (preview.extension != 'pdf') {
          return buildDocumentFilePreview(
            bytes,
            preview.extension,
            onPageCount: preview.extension == 'docx'
                ? _persistDetectedPageCount
                : null,
          );
        }
        _pdfController ??= PdfControllerPinch(
          document: PdfDocument.openData(bytes),
          initialPage: _initialPage,
        );
        return PdfViewPinch(
          controller: _pdfController!,
          onPageChanged: (page) {
            if (!mounted) return;
            setState(() {
              _currentPage = page - 1;
              _hasReadPage = true;
            });
            _startActiveInterval();
            unawaited(
              _documentUseCases
                  .updateReadingProgress(
                    documentId: widget.documentId,
                    currentPage: page,
                    totalPages: _pdfController?.pagesCount ?? _document.pages,
                  )
                  .catchError((_) {}),
            );
          },
        );
      },
    );
  }

  void _persistDetectedPageCount(int pageCount) {
    if (pageCount < 1 || (_documentOrNull?.pages ?? 0) > 0) return;
    unawaited(
      () async {
        await _documentUseCases.updateDocumentPageCount(
          widget.documentId,
          pageCount,
        );
        if (mounted) setState(() {});
      }().catchError((_) {}),
    );
  }

  Future<void> _startDownload() async {
    final document = _document;
    if (!document.isAvailable) return;
    final documentUseCases = ref.read(documentUseCasesProvider);
    var savedSize = document.size;
    final selectedFormat = await showModalBottomSheet<DocumentDownloadFormat>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DownloadSheet(
        document: document,
        onDownload: (format, onProgress, onSizeReady) async {
          Uint8List? originalBytes;
          Uint8List? outputBytes;
          final originalName = _downloadFileName(document);
          final outputName = format == DocumentDownloadFormat.zip
              ? '$originalName.zip'
              : originalName;
          final outputExtension = format == DocumentDownloadFormat.zip
              ? 'zip'
              : originalName.split('.').last;
          final didSave = await saveDocumentFile(
            fileName: outputName,
            mimeType: format == DocumentDownloadFormat.zip
                ? 'application/zip'
                : _mimeTypeFor(outputExtension),
            loadBytes: () async {
              final bytes = await documentUseCases.downloadDocumentBytes(
                document.id,
                onProgress: onProgress,
              );
              if (bytes.isEmpty) {
                throw StateError('Không tải được dữ liệu của tệp.');
              }
              originalBytes = bytes;
              if (format == DocumentDownloadFormat.zip) {
                final archive = Archive()
                  ..files.add(ArchiveFile(originalName, bytes.length, bytes));
                final encoded = ZipEncoder().encode(archive, level: 9);
                if (encoded == null || encoded.isEmpty) {
                  throw StateError('Không thể tạo tệp ZIP.');
                }
                outputBytes = Uint8List.fromList(encoded);
              } else {
                outputBytes = bytes;
              }
              savedSize = _formatByteSize(outputBytes!.length);
              onSizeReady(savedSize);
              return outputBytes!;
            },
          );
          if (!didSave) return false;
          final bytes = originalBytes;
          if (bytes == null) return false;
          await documentUseCases.cacheDownloadedDocument(document.id, bytes);
          return true;
        },
      ),
    );
    if (selectedFormat == null || !mounted) return;

    documentUseCases.markDownloaded(document.id);
    unawaited(documentUseCases.recordDownload(document.id).catchError((_) {}));
    if (!mounted) return;
    final successDocument = document.copyWith(size: savedSize);
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0x99F6EBC4),
      builder: (dialogContext) => DownloadSuccessPopup(
        document: successDocument,
        onViewNow: () {
          Navigator.of(dialogContext).pop();
          Navigator.of(context).pushReplacementNamed<void, void>(
            '/documents/viewer/${Uri.encodeComponent(document.id)}',
            arguments: document.id,
          );
        },
        onSaveToLibrary: () {
          ref.read(documentUseCasesProvider).saveToLibrary(document.id);
          Navigator.of(dialogContext).pop();
          Navigator.of(context).pushNamed<void>('/documents/library');
        },
        onClose: () => Navigator.of(dialogContext).pop(),
      ),
    );
  }

  String _formatByteSize(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / 1024 / 1024).toStringAsFixed(1)}MB';
    }
    return '${(bytes / 1024).toStringAsFixed(0)}KB';
  }

  void _summarizeCurrentDocument() {
    final document = _document;
    if (!document.isAvailable) return;
    Navigator.of(context, rootNavigator: true).pushNamed<void>(
      '/ai/summary',
      arguments: AiSummaryRequest(
        title: document.title,
        documentId: document.id,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final documentUseCases = _documentUseCases;
    final document = _documentOrNull;
    if (document == null || !document.isAvailable) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: AuthBackground(
          child: SafeArea(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Tài liệu không còn khả dụng.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: const Text('Quay lại'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AuthBackground(
        child: SafeArea(
          child: Column(
            children: [
              _ViewerHeader(
                document: document,
                onBack: () => Navigator.of(context).maybePop(),
                onToggleSaved: () => documentUseCases.toggleSaved(document.id),
                onOpenLibrary: () =>
                    Navigator.of(context).pushNamed('/documents/library'),
                onSummarize: _summarizeCurrentDocument,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(21, 10, 21, 8),
                child: _ViewerContextCard(
                  document: _document,
                  extension: _extensionFor(document),
                  currentPage: _currentPage + 1,
                  onToggleSaved: () =>
                      documentUseCases.toggleSaved(document.id),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 21),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: ColoredBox(
                      color: const Color(0xFFE3E6EB),
                      child: _buildDocumentPreview(),
                    ),
                  ),
                ),
              ),
              if (_showAiHint)
                Padding(
                  padding: const EdgeInsets.fromLTRB(21, 8, 21, 0),
                  child: AiHintBanner(
                    onDismiss: () => setState(() => _showAiHint = false),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(21, 8, 21, 10),
                child: SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: FilledButton(
                    onPressed: _startDownload,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFDFA841),
                      foregroundColor: const Color(0xFF1F2A44),
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text('Tải xuống (${document.size})'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _downloadFileName(StudyDocument document) {
  final path = document.filePath?.split('?').first ?? '';
  final pathExtension = path.contains('.') ? path.split('.').last : '';
  final supportedExtensions = {'pdf', 'docx', 'doc', 'pptx', 'ppt', 'txt'};
  final extension = supportedExtensions.contains(pathExtension.toLowerCase())
      ? pathExtension.toLowerCase()
      : _extensionFromType(document.type);
  final safeTitle = document.title.trim().replaceAll(
    RegExp(r'[\\/:*?"<>|]'),
    '_',
  );
  final title = safeTitle.isEmpty ? 'tai-lieu' : safeTitle;
  return title.toLowerCase().endsWith('.$extension')
      ? title
      : '$title.$extension';
}

String _extensionFromType(String type) {
  final normalized = type.toLowerCase();
  for (final extension in const ['pdf', 'docx', 'doc', 'pptx', 'ppt', 'txt']) {
    if (normalized == extension || normalized.endsWith('/$extension')) {
      return extension;
    }
  }
  return 'bin';
}

String _mimeTypeFor(String extension) => switch (extension) {
  'pdf' => 'application/pdf',
  'doc' => 'application/msword',
  'docx' =>
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'ppt' => 'application/vnd.ms-powerpoint',
  'pptx' =>
    'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  'txt' => 'text/plain',
  _ => 'application/octet-stream',
};

class _ViewerHeader extends StatelessWidget {
  const _ViewerHeader({
    required this.document,
    required this.onBack,
    required this.onToggleSaved,
    required this.onOpenLibrary,
    required this.onSummarize,
  });

  final StudyDocument document;
  final VoidCallback onBack;
  final VoidCallback onToggleSaved;
  final VoidCallback onOpenLibrary;
  final VoidCallback onSummarize;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE9CFA5), Color(0xFFF0E3D3)],
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              onPressed: onBack,
              tooltip: 'Quay lại',
              padding: EdgeInsets.zero,
              icon: SvgPicture.asset(
                'assets/images/documents/viewer_back.svg',
                width: 23,
                height: 23,
              ),
            ),
          ),
          const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Xem tài liệu',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 17,
                  height: 21 / 17,
                  fontWeight: FontWeight.w800,
                  color: AuthColors.navy,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Kho giáo trình & đề thi V-Study',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10,
                  height: 13 / 10,
                  fontWeight: FontWeight.w600,
                  color: AuthColors.grayBlue,
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: onSummarize,
                  tooltip: 'Tóm tắt bằng AI',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 34,
                    height: 44,
                  ),
                  icon: const Icon(
                    Icons.auto_awesome,
                    size: 20,
                    color: AuthColors.navy,
                  ),
                ),
                IconButton(
                  onPressed: onOpenLibrary,
                  tooltip: 'Thư viện tài liệu',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 30,
                    height: 44,
                  ),
                  icon: SvgPicture.asset(
                    'assets/images/documents/library_bookmarks.svg',
                    width: 22,
                    height: 22,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ViewerContextCard extends StatelessWidget {
  const _ViewerContextCard({
    required this.document,
    required this.extension,
    required this.currentPage,
    required this.onToggleSaved,
  });

  final StudyDocument document;
  final String extension;
  final int currentPage;
  final VoidCallback onToggleSaved;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEAD0A9),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            offset: Offset(0, 1),
            blurRadius: 2,
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              _FormatTag(extension: extension),
              const SizedBox(width: 5),
              SvgPicture.asset(
                'assets/images/documents/viewer_verified.svg',
                width: 15,
                height: 15,
              ),
              const SizedBox(width: 4),
              const Text(
                'Đã thẩm định',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF825100),
                ),
              ),
              const Spacer(),
              _RoundToolButton(
                tooltip: 'Tìm từ khóa',
                iconAsset: 'assets/images/documents/viewer_search.svg',
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Tìm trong tài liệu sẽ sớm khả dụng.'),
                  ),
                ),
              ),
              const SizedBox(width: 5),
              _RoundToolButton(
                tooltip: document.isSaved ? 'Bỏ lưu' : 'Lưu trang',
                iconAsset: 'assets/images/documents/viewer_bookmark.svg',
                fill: const Color(0xFFFFDCC3),
                onPressed: onToggleSaved,
              ),
              const SizedBox(width: 5),
              _RoundToolButton(
                tooltip: 'Chia sẻ tài liệu',
                iconAsset: 'assets/images/documents/viewer_share.svg',
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Chia sẻ tài liệu sẽ sớm khả dụng.'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: Text(
                  document.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 15,
                    height: 16 / 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.black,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: const BoxDecoration(
                  color: Color(0xFFF1EDE6),
                  borderRadius: BorderRadius.all(Radius.circular(99)),
                ),
                child: Text(
                  'Trang ${currentPage.toString().padLeft(2, '0')} / ${document.pages}',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _viewerWarmText,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FormatTag extends StatelessWidget {
  const _FormatTag({required this.extension});

  final String extension;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: const BoxDecoration(
        color: Color(0xFFDAE2FD),
        borderRadius: BorderRadius.all(Radius.circular(99)),
      ),
      child: Text(
        extension.toUpperCase(),
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 9,
          fontWeight: FontWeight.w700,
          color: Color(0xFF131B2E),
        ),
      ),
    );
  }
}

class _RoundToolButton extends StatelessWidget {
  const _RoundToolButton({
    required this.tooltip,
    required this.iconAsset,
    required this.onPressed,
    this.fill = const Color(0xFFF1EDE6),
  });

  final String tooltip;
  final String iconAsset;
  final VoidCallback onPressed;
  final Color fill;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: fill,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: SizedBox.square(
          dimension: 32,
          child: Center(
            child: SvgPicture.asset(iconAsset, width: 15, height: 15),
          ),
        ),
      ),
    );
  }
}
