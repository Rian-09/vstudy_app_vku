import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_application_1/core/theme/auth_theme.dart';
import 'package:flutter_application_1/core/widgets/auth_widgets.dart';
import 'package:flutter_application_1/features/ai_planner/data/models/ai_models.dart';
import 'package:flutter_application_1/features/documents/data/models/document.dart';
import 'package:flutter_application_1/features/documents/presentation/providers/document_providers.dart';
import 'package:flutter_application_1/features/documents/presentation/widgets/document_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:pdfx/pdfx.dart';

const _viewerWarmText = Color(0xFF554336);

class DocumentViewerScreen extends ConsumerStatefulWidget {
  const DocumentViewerScreen({super.key, required this.documentId});

  final String documentId;

  @override
  ConsumerState<DocumentViewerScreen> createState() =>
      _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends ConsumerState<DocumentViewerScreen> {
  int _currentPage = 0;
  bool _showAiHint = true;
  bool _hasReadPage = false;
  final DateTime _sessionStartedAt = DateTime.now();
  PdfControllerPinch? _pdfController;
  late final Future<Uint8List?> _pdfFuture;

  @override
  void initState() {
    super.initState();
    _pdfFuture = _loadPdf();
  }

  Future<Uint8List?> _loadPdf() {
    final document = ref
        .read(documentUseCasesProvider)
        .findById(widget.documentId);
    if (document == null || document.type.toLowerCase() != 'pdf') {
      return Future.value(null);
    }
    return ref
        .read(documentUseCasesProvider)
        .getDocumentBytes(widget.documentId);
  }

  StudyDocument get _document =>
      ref.read(documentUseCasesProvider).findById(widget.documentId) ??
      ref.read(documentUseCasesProvider).documents.first;

  @override
  void dispose() {
    _pdfController?.dispose();
    if (_hasReadPage) {
      unawaited(
        ref
            .read(documentUseCasesProvider)
            .recordReadingSession(
              documentId: widget.documentId,
              startedAt: _sessionStartedAt,
              endedAt: DateTime.now(),
            )
            .catchError((_) {}),
      );
    }
    super.dispose();
  }

  Widget _buildPdfPreview() {
    return FutureBuilder<Uint8List?>(
      future: _pdfFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final bytes = snapshot.data;
        if (bytes == null || bytes.isEmpty) {
          final message = _document.type.toLowerCase() == 'pdf'
              ? 'Tài liệu chưa có file PDF hoặc chưa được tải xuống.'
              : 'Đã lưu tài liệu. Hiện tại ứng dụng chỉ hỗ trợ xem trước PDF.';
          return Center(
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: _viewerWarmText),
            ),
          );
        }
        _pdfController ??= PdfControllerPinch(
          document: PdfDocument.openData(bytes),
        );
        return PdfViewPinch(
          controller: _pdfController!,
          onPageChanged: (page) {
            setState(() {
              _currentPage = page - 1;
              _hasReadPage = true;
            });
            unawaited(
              ref
                  .read(documentUseCasesProvider)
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

  Future<void> _startDownload() async {
    final document = _document;
    final offlinePdf = await showModalBottomSheet<OfflinePdf>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DownloadSheet(document: document),
    );
    if (offlinePdf == null || !mounted) return;

    if (document.filePath == null || document.filePath!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tài liệu này chưa có file PDF trên máy chủ.'),
        ),
      );
      return;
    }

    try {
      await ref.read(documentUseCasesProvider).downloadDocument(document.id);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể tải tài liệu. Vui lòng thử lại khi online.'),
        ),
      );
      return;
    }

    ref.read(documentUseCasesProvider).markDownloaded(document.id);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0x99F6EBC4),
      builder: (dialogContext) => DownloadSuccessPopup(
        document: _document,
        onViewNow: () => Navigator.of(dialogContext).pop(),
        onSaveToLibrary: () {
          ref.read(documentUseCasesProvider).saveToLibrary(document.id);
          Navigator.of(dialogContext).pop();
          Navigator.of(context).pushNamed<void>('/documents/library');
        },
        onClose: () => Navigator.of(dialogContext).pop(),
      ),
    );
  }

  void _summarizeCurrentDocument() {
    final document = _document;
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
    final documentUseCases = ref.read(documentUseCasesProvider);
    final document = _document;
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
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(21, 10, 21, 24),
                      child: Column(
                        children: [
                          _ViewerContextCard(
                            document: _document,
                            currentPage: _currentPage + 1,
                            onToggleSaved: () =>
                                documentUseCases.toggleSaved(document.id),
                          ),
                          const SizedBox(height: 24),
                          Center(
                            child: SizedBox(
                              width: constraints.maxWidth - 34,
                              height: 460,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: _buildPdfPreview(),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          if (_showAiHint)
                            AiHintBanner(
                              onDismiss: () =>
                                  setState(() => _showAiHint = false),
                            ),
                          const SizedBox(height: 34),
                          SizedBox(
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
                        ],
                      ),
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
}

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
    required this.currentPage,
    required this.onToggleSaved,
  });

  final StudyDocument document;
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
              const _FormatTag(),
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
  const _FormatTag();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: const BoxDecoration(
        color: Color(0xFFDAE2FD),
        borderRadius: BorderRadius.all(Radius.circular(99)),
      ),
      child: const Text(
        'PDF',
        style: TextStyle(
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
