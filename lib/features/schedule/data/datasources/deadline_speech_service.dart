import 'package:speech_to_text/speech_to_text.dart';

class DeadlineSpeechService {
  DeadlineSpeechService._();

  static final instance = DeadlineSpeechService._();

  final SpeechToText _speech = SpeechToText();
  Future<bool>? _initialization;
  void Function(String)? _onStatus;
  void Function(String)? _onError;

  bool get isListening => _speech.isListening;

  Future<bool> initialize({
    required void Function(String) onStatus,
    required void Function(String) onError,
  }) async {
    _onStatus = onStatus;
    _onError = onError;
    final initialization = _initialization ??= _speech.initialize(
      onStatus: (status) => _onStatus?.call(status),
      onError: (error) => _onError?.call(error.errorMsg),
    );
    final available = await initialization;
    if (!available) _initialization = null;
    return available;
  }

  Future<List<LocaleName>> locales() => _speech.locales();

  Future<void> listen({
    required String localeId,
    required SpeechResultListener onResult,
  }) async {
    await _speech.listen(
      onResult: onResult,
      listenOptions: SpeechListenOptions(
        localeId: localeId,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 5),
        listenMode: ListenMode.dictation,
        cancelOnError: true,
      ),
    );
  }

  Future<void> stop() => _speech.stop();
}
