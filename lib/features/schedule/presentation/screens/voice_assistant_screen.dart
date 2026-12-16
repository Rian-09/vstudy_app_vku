import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/services/answer_composer.dart';
import '../../domain/services/intent_parser.dart';
import '../providers/schedule_providers.dart';

class VoiceAssistantScreen extends ConsumerStatefulWidget {
  const VoiceAssistantScreen({super.key});

  @override
  ConsumerState<VoiceAssistantScreen> createState() =>
      _VoiceAssistantScreenState();
}

class _VoiceAssistantScreenState extends ConsumerState<VoiceAssistantScreen> {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();
  final TextEditingController _input = TextEditingController();
  String _transcript = '';
  String _answer = '';
  bool _listening = false;
  bool _speechAvailable = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _initializeSpeech();
    _tts.setLanguage('vi-VN');
  }

  Future<void> _initializeSpeech() async {
    final available = await _speech.initialize(
      onStatus: (status) {
        if (mounted) setState(() => _listening = status == 'listening');
      },
    );
    if (mounted) setState(() => _speechAvailable = available);
  }

  Future<void> _toggleListening() async {
    if (!_speechAvailable) return;
    if (_listening) {
      await _speech.stop();
    } else {
      setState(() => _transcript = '');
      await _speech.listen(
        localeId: 'vi_VN',
        onResult: (result) {
          if (!mounted) return;
          setState(() {
            _transcript = result.recognizedWords;
            _input.text = _transcript;
            _input.selection = TextSelection.collapsed(
              offset: _input.text.length,
            );
          });
          if (result.finalResult) _answerQuestion(_transcript);
        },
      );
    }
  }

  Future<void> _answerQuestion(String question) async {
    if (question.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      var intent = const IntentParser().parse(question);
      if (intent.type == VoiceQuestionType.unknown || intent.date == null) {
        intent = await _parseFallback(question, intent);
      }
      if (intent.type == VoiceQuestionType.unknown || intent.date == null) {
        setState(
          () => _answer = 'Mình chưa xác định được nội dung hoặc ngày cần hỏi. Bạn thử nói rõ ngày, ví dụ “mai”.',
        );
        return;
      }
      final events = await ref.read(scheduleRepositoryProvider).getEvents();
      final answer = const AnswerComposer().compose(
        type: intent.type,
        date: intent.date!,
        events: events,
      );
      if (!mounted) return;
      setState(() => _answer = answer);
      await _tts.speak(answer);
    } catch (error) {
      if (mounted) {
        setState(() => _answer = 'Chưa thể tra cứu lịch lúc này: $error');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<ParsedVoiceIntent> _parseFallback(
    String question,
    ParsedVoiceIntent fallback,
  ) async {
    final response = await Supabase.instance.client.functions.invoke(
      'parse-voice-intent',
      body: {
        'text': question,
        'today': DateTime.now().toIso8601String().substring(0, 10),
      },
    );
    if (response.data is! Map) return fallback;
    final data = Map<String, dynamic>.from(response.data as Map);
    final type = switch (data['type']) {
      'schedule' => VoiceQuestionType.schedule,
      'deadline' => VoiceQuestionType.deadline,
      'both' => VoiceQuestionType.both,
      _ => VoiceQuestionType.unknown,
    };
    final date = DateTime.tryParse(data['date'] as String? ?? '');
    return ParsedVoiceIntent(type: type, date: date);
  }

  @override
  void dispose() {
    _speech.stop();
    _tts.stop();
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Trợ lý giọng nói')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Hỏi bằng giọng nói hoặc nhập câu hỏi về lịch học và deadline.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 20),
        Center(
          child: FilledButton.icon(
            onPressed: _speechAvailable && !_busy ? _toggleListening : null,
            icon: Icon(_listening ? Icons.mic_off : Icons.mic),
            label: Text(_listening ? 'Dừng nghe' : 'Bắt đầu nói'),
          ),
        ),
        if (!_speechAvailable) ...[
          const SizedBox(height: 8),
          const Center(
            child: Text(
              'Nhận diện giọng nói chưa khả dụng. Bạn có thể nhập câu hỏi bên dưới.',
            ),
          ),
        ],
        const SizedBox(height: 20),
        TextField(
          controller: _input,
          minLines: 1,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: 'Câu hỏi của bạn',
            hintText: 'Ví dụ: Mai mình có tiết gì, có deadline nào không?',
            suffixIcon: IconButton(
              tooltip: 'Gửi câu hỏi',
              onPressed: _busy ? null : () => _answerQuestion(_input.text),
              icon: const Icon(Icons.send),
            ),
          ),
          onSubmitted: _answerQuestion,
        ),
        if (_transcript.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text('Bạn đã nói: $_transcript'),
        ],
        if (_busy) ...[
          const SizedBox(height: 20),
          const Center(child: CircularProgressIndicator()),
        ],
        if (_answer.isNotEmpty) ...[
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(_answer),
            ),
          ),
        ],
      ],
    ),
  );
}
