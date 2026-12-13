import 'dart:convert';
import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

int _nextPreviewId = 0;

Widget buildDocumentFilePreview(
  Uint8List bytes,
  String extension, {
  ValueChanged<int>? onPageCount,
}) => _WebDocumentFilePreview(
  bytes: bytes,
  extension: extension,
  onPageCount: onPageCount,
);

Widget buildPdfUrlPreview(String url, {required int page}) =>
    _WebPdfUrlPreview(url: url, page: page);

class _WebPdfUrlPreview extends StatefulWidget {
  const _WebPdfUrlPreview({required this.url, required this.page});

  final String url;
  final int page;

  @override
  State<_WebPdfUrlPreview> createState() => _WebPdfUrlPreviewState();
}

class _WebPdfUrlPreviewState extends State<_WebPdfUrlPreview> {
  late final String _viewType;

  @override
  void initState() {
    super.initState();
    _viewType = 'document-pdf-${_nextPreviewId++}';
    final iframe = web.HTMLIFrameElement()
      ..title = 'Bản xem trước PDF'
      ..style.border = '0'
      ..style.width = '100%'
      ..style.height = '100%'
      ..src =
          '${widget.url}#page=${widget.page}&toolbar=1&navpanes=0&view=FitH';
    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => iframe,
    );
  }

  @override
  Widget build(BuildContext context) => HtmlElementView(viewType: _viewType);
}

class _WebDocumentFilePreview extends StatefulWidget {
  const _WebDocumentFilePreview({
    required this.bytes,
    required this.extension,
    this.onPageCount,
  });

  final Uint8List bytes;
  final String extension;
  final ValueChanged<int>? onPageCount;

  @override
  State<_WebDocumentFilePreview> createState() =>
      _WebDocumentFilePreviewState();
}

class _WebDocumentFilePreviewState extends State<_WebDocumentFilePreview> {
  late final String _viewType;
  StreamSubscription<web.MessageEvent>? _messageSubscription;

  @override
  void initState() {
    super.initState();
    _messageSubscription = web.window.onMessage.listen(_onPageCountMessage);
    _viewType = 'document-preview-${_nextPreviewId++}';
    final iframe = web.HTMLIFrameElement()
      ..title = 'Bản xem trước ${widget.extension.toUpperCase()}'
      ..style.border = '0'
      ..style.width = '100%'
      ..style.height = '100%'
      ..setAttribute('allow', 'clipboard-read; clipboard-write')
      ..setAttribute(
        'srcdoc',
        _buildPreviewHtml(widget.bytes, widget.extension),
      );
    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => iframe,
    );
  }

  void _onPageCountMessage(web.MessageEvent event) {
    final callback = widget.onPageCount;
    final data = event.data;
    if (callback == null || data == null || !data.isA<JSObject>()) return;
    final message = data as JSObject;
    final type = message.getProperty<JSString>('type'.toJS).toDart;
    if (type != 'vstudy-document-page-count') return;
    final count = message.getProperty<JSNumber>('count'.toJS).toDartInt;
    if (count > 0) callback(count);
  }

  @override
  void dispose() {
    _messageSubscription?.cancel();
    super.dispose();
  }

  String _buildPreviewHtml(Uint8List bytes, String extension) {
    final encoded = base64Encode(bytes);
    final baseUrl = Uri.base.toString();
    return '''
<!doctype html>
<html lang="vi">
<head>
  <meta charset="utf-8">
  <base href="$baseUrl">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <style>
    * { box-sizing: border-box; }
    html, body { margin: 0; width: 100%; min-height: 100%; font: 14px/1.65 Arial, sans-serif; color: #20283b; overflow-x: hidden; }
    body { padding: 18px; background: #e3e6eb; }
    #preview { margin: 0 auto; max-width: 960px; }
    .loading, .error { padding: 16px; border-radius: 10px; background: white; }
    .error { color: #a51d1d; white-space: pre-wrap; }
    .slide { margin: 0 auto 18px; padding: 22px; min-height: 180px; background: white; border: 1px solid #d9dee8; border-radius: 12px; box-shadow: 0 2px 8px #17213a12; }
    .slide h2 { margin: 0 0 12px; color: #334e88; font-size: 13px; text-transform: uppercase; }
    .docx-wrapper { display: block !important; width: 100% !important; padding: 0 !important; background: transparent !important; overflow: visible !important; }
    .docx { box-sizing: border-box !important; display: block !important; width: 100% !important; max-width: 100% !important; min-height: 100% !important; height: auto !important; margin: 0 auto 18px !important; padding: 18px !important; overflow: visible !important; }
    .docx table { width: 100% !important; max-width: 100% !important; table-layout: fixed !important; }
    .docx td, .docx th { max-width: 100% !important; overflow-wrap: anywhere !important; word-break: break-word !important; white-space: normal !important; }
    .docx img { max-width: 100% !important; height: auto !important; object-fit: contain; }
  </style>
</head>
<body>
  <main id="preview"><p class="loading">Đang dựng bản xem trước...</p></main>
  <script src="document_preview_bundle.js"></script>
  <script>
    window.renderStudyDocumentPreview(
      document.getElementById('preview'), '$extension', '$encoded'
    ).catch((error) => {
      const root = document.getElementById('preview');
      root.replaceChildren();
      const message = document.createElement('p');
      message.className = 'error';
      message.textContent = 'Không thể dựng bản xem trước: ' + (error?.message || error);
      root.append(message);
    });
  </script>
</body>
</html>
''';
  }

  @override
  Widget build(BuildContext context) => HtmlElementView(viewType: _viewType);
}
