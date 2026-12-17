import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:vosk_flutter_fixed/vosk_flutter.dart';

import '../../domain/services/intent_parser.dart';

/// Uses an on-device Vietnamese model for silent, app-open wake phrase listening.
class VoiceWakeWordListener extends StatefulWidget {
  const VoiceWakeWordListener({super.key, required this.onWakeWord});

  final Future<void> Function() onWakeWord;

  @override
  State<VoiceWakeWordListener> createState() => _VoiceWakeWordListenerState();
}

class _VoiceWakeWordListenerState extends State<VoiceWakeWordListener>
    with WidgetsBindingObserver {
  static const _modelUrl =
      'https://alphacephei.com/vosk/models/vosk-model-small-vn-0.4.zip';

  final VoskFlutterPlugin _vosk = VoskFlutterPlugin.instance();
  SpeechService? _speech;
  Recognizer? _recognizer;
  Model? _model;
  StreamSubscription<String>? _partialSubscription;
  StreamSubscription<String>? _resultSubscription;
  bool _ready = false;
  bool _initializing = false;
  bool _handlingWakeWord = false;
  bool _disposed = false;
  String _status = 'Đang tải bộ nhận diện tiếng Việt…';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  Future<void> _initialize() async {
    if (_disposed || _initializing || _speech != null) return;
    _initializing = true;
    try {
      final modelPath = await ModelLoader().loadFromNetwork(_modelUrl);
      if (_disposed) return;
      _model = await _vosk.createModel(modelPath);
      _recognizer = await _vosk.createRecognizer(
        model: _model!,
        sampleRate: 16000,
        grammar: const [
          'trợ lý ơi',
          'trợ lí ơi',
          'này trợ lý',
          'này trợ lí',
          'hey v study',
          'hey vstudy',
          '[unk]',
        ],
      );
      _speech = await _vosk.initSpeechService(_recognizer!);
      _partialSubscription = _speech!.onPartial().listen(_checkRecognition);
      _resultSubscription = _speech!.onResult().listen(_checkRecognition);
      _ready = true;
      _status = 'Đang nghe “Trợ lý ơi” · gọi để hỏi ngay';
      if (mounted) setState(() {});
      await _startListening();
    } catch (error) {
      debugPrint('Vosk wake listener initialization failed: $error');
      _status = 'Chưa bật được nghe ngoại tuyến · kiểm tra micro và mạng';
      if (mounted) setState(() {});
    } finally {
      _initializing = false;
    }
  }

  void _checkRecognition(String payload) {
    if (_handlingWakeWord || _disposed) return;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map<String, dynamic>) return;
      final words = (decoded['text'] ?? decoded['partial'] ?? '').toString();
      if (_isWakePhrase(words)) unawaited(_handleWakeWord());
    } catch (_) {
      // Ignore malformed/empty recognizer events.
    }
  }

  bool _isWakePhrase(String value) {
    final text = normalizeVietnamese(value)
        .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return RegExp(r'\b(tro ly oi|tro li oi|nay tro ly|nay tro li)\b')
            .hasMatch(text) ||
        RegExp(
          r'\b(hey|hei|hay)\b.*\b(v\s*study|vstudy|vi\s*study|vi\s*stu\s*dy)\b',
        ).hasMatch(text);
  }

  Future<void> _startListening() async {
    if (_disposed || !_ready ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    try {
      await _speech?.start(onRecognitionError: (_) {
        if (!_handlingWakeWord && !_disposed) {
          Future<void>.delayed(const Duration(seconds: 2), _startListening);
        }
      });
    } catch (_) {
      // Keep the app usable when microphone access is unavailable.
    }
  }

  Future<void> _handleWakeWord() async {
    if (_handlingWakeWord || _disposed) return;
    _handlingWakeWord = true;
    await _speech?.stop();
    try {
      await widget.onWakeWord();
    } finally {
      _handlingWakeWord = false;
      await _startListening();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_speech == null) {
        unawaited(_initialize());
      } else {
        unawaited(_startListening());
      }
    } else {
      unawaited(_speech?.stop());
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_partialSubscription?.cancel());
    unawaited(_resultSubscription?.cancel());
    unawaited(_speech?.dispose());
    _recognizer?.dispose();
    _model?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.fromLTRB(16, 3, 16, 3),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: _ready ? const Color(0xFFE9F5EC) : const Color(0xFFFFF4DB),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Icon(
          _ready ? Icons.mic : Icons.mic_off,
          size: 15,
          color: _ready ? const Color(0xFF2F7D46) : const Color(0xFF9B6B00),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            _status,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10),
          ),
        ),
      ],
    ),
  );
}
