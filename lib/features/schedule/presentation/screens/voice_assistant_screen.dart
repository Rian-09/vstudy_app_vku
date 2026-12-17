import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../documents/presentation/providers/document_providers.dart';
import '../../../quiz/data/datasources/quiz_service.dart';
import '../../../quiz/data/models/quiz_models.dart';
import '../../domain/services/answer_composer.dart';
import '../../domain/services/intent_parser.dart';
import '../providers/schedule_providers.dart';

class VoiceAssistantRouteArgs {
  const VoiceAssistantRouteArgs({this.autoListenForQuestion = false});
  final bool autoListenForQuestion;
}

class VoiceAssistantScreen extends ConsumerStatefulWidget {
  const VoiceAssistantScreen({super.key, this.autoListenForQuestion = false});

  final bool autoListenForQuestion;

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
  String _speechStatus = 'Đang kiểm tra micro và nhận diện tiếng Việt…';
  String? _speechError;
  String? _vietnameseLocaleId;
  bool _listening = false;
  bool _speechAvailable = false;
  bool _busy = false;
  bool _wakeMode = false;
  bool _awaitingQuestion = false;
  bool _wakeRestartQueued = false;

  @override
  void initState() {
    super.initState();
    _initializeSpeech();
    _tts.setLanguage('vi-VN');
  }

  Future<void> _initializeSpeech() async {
    try {
      final available = await _speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          setState(() {
            _listening = status == 'listening';
            if (_wakeMode && status == 'done') {
              if (_awaitingQuestion) {
                _queueQuestionRestart();
              } else {
                _queueWakeRestart();
              }
            }
            _speechStatus = switch (status) {
              'listening' => 'Đang nghe… hãy nói rõ câu hỏi của bạn.',
              'notListening' || 'done' =>
                'Đã dừng nghe. Bạn có thể kiểm tra câu nhận diện rồi gửi.',
              _ => _speechStatus,
            };
          });
        },
        onError: (error) {
          if (!mounted) return;
          setState(() {
            _listening = false;
            _speechError = _speechErrorMessage(error.errorMsg);
            _speechStatus = _wakeMode
                ? 'Đang thử nghe lại từ khóa…'
                : 'Không nhận diện được giọng nói.';
          });
          if (_wakeMode) {
            if (_awaitingQuestion) {
              _queueQuestionRestart();
            } else {
              _queueWakeRestart();
            }
          }
        },
      );
      String? localeId;
      if (available) {
        final locales = await _speech.locales();
        for (final locale in locales) {
          final id = locale.localeId.toLowerCase().replaceAll('_', '-');
          if (id == 'vi-vn' || id.startsWith('vi-')) {
            localeId = locale.localeId;
            break;
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _speechAvailable = available && localeId != null;
        _vietnameseLocaleId = localeId;
        _speechStatus = !available
            ? 'Thiết bị chưa bật dịch vụ nhận diện giọng nói.'
            : localeId == null
            ? 'Thiết bị chưa cài dữ liệu nhận diện tiếng Việt.'
            : 'Sẵn sàng nhận diện tiếng Việt.';
      });
      if (available && localeId != null) {
        if (widget.autoListenForQuestion) {
          setState(() => _wakeMode = true);
          await _captureQuestion();
        } else {
          await _toggleWakeMode();
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _speechAvailable = false;
        _speechStatus = 'Không khởi tạo được nhận diện giọng nói.';
      });
    }
  }

  Future<void> _toggleListening() async {
    if (!_speechAvailable) return;
    if (_wakeMode) {
      setState(() {
        _wakeMode = false;
        _awaitingQuestion = false;
      });
    }
    if (_listening) {
      await _speech.stop();
    } else {
      setState(() {
        _transcript = '';
        _answer = '';
        _speechError = null;
        _speechStatus = 'Đang mở micro…';
      });
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          localeId: _vietnameseLocaleId,
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 5),
          listenMode: stt.ListenMode.dictation,
          cancelOnError: false,
          partialResults: true,
        ),
        onResult: (result) {
          if (!mounted) return;
          setState(() {
            _transcript = result.recognizedWords;
            _input.text = _transcript;
            _input.selection = TextSelection.collapsed(
              offset: _input.text.length,
            );
          });
          if (result.finalResult && _transcript.trim().isEmpty) {
            setState(() {
              _speechError = 'Chưa nghe rõ câu hỏi. Hãy thử nói gần micro hơn.';
            });
          } else if (result.finalResult) {
            _answerQuestion(_transcript);
          }
        },
      );
    }
  }

  Future<void> _toggleWakeMode() async {
    if (!_speechAvailable || _busy) return;
    if (_wakeMode) {
      setState(() {
        _wakeMode = false;
        _awaitingQuestion = false;
        _speechStatus = 'Đã tắt chế độ chờ từ khóa.';
      });
      await _speech.stop();
      return;
    }
    setState(() {
      _wakeMode = true;
      _awaitingQuestion = false;
      _speechError = null;
      _speechStatus = 'Đang chờ “Trợ lý ơi” hoặc “Hey V-STUDY”…';
    });
    await _listenForWakePhrase();
  }

  Future<void> _listenForWakePhrase() async {
    if (!mounted || !_wakeMode || _awaitingQuestion || _busy) return;
    await _speech.listen(
      listenOptions: stt.SpeechListenOptions(
        localeId: _vietnameseLocaleId,
        listenFor: const Duration(seconds: 25),
        pauseFor: const Duration(seconds: 3),
        listenMode: stt.ListenMode.dictation,
        cancelOnError: false,
        partialResults: true,
      ),
      onResult: (result) {
        if (mounted && _wakeMode && _isWakePhrase(result.recognizedWords)) {
          _captureQuestion();
        }
      },
    );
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

  Future<void> _captureQuestion() async {
    if (!mounted || !_wakeMode || _awaitingQuestion) return;
    setState(() {
      _awaitingQuestion = true;
      _transcript = '';
      _speechStatus = 'Mình nghe đây. Hãy hỏi về lịch học hoặc deadline.';
    });
    await _speech.stop();
    await _tts.speak('Xin chào bạn, có cần giúp gì không?');
    if (!mounted || !_wakeMode) return;
    await _listenForQuestion();
  }

  Future<void> _listenForQuestion() async {
    if (!mounted || !_wakeMode || !_awaitingQuestion || _busy) return;
    await _speech.listen(
      listenOptions: stt.SpeechListenOptions(
        localeId: _vietnameseLocaleId,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 6),
        listenMode: stt.ListenMode.dictation,
        cancelOnError: false,
        partialResults: true,
      ),
      onResult: _handleQuestionResult,
    );
  }

  void _handleQuestionResult(SpeechRecognitionResult result) {
    if (!mounted || !_wakeMode) return;
    setState(() {
      _transcript = result.recognizedWords;
      _input.text = _transcript;
    });
    if (!result.finalResult) return;
    if (_transcript.trim().isEmpty) {
      setState(() => _speechError = 'Chưa nghe rõ câu hỏi. Bạn cứ hỏi lại nhé.');
      _queueQuestionRestart();
    } else {
      _answerQuestion(_transcript);
    }
  }

  void _queueQuestionRestart() {
    if (_wakeRestartQueued) return;
    _wakeRestartQueued = true;
    Future<void>.delayed(const Duration(milliseconds: 700), () async {
      _wakeRestartQueued = false;
      if (mounted && _wakeMode && _awaitingQuestion && !_busy) {
        await _listenForQuestion();
      }
    });
  }

  void _queueWakeRestart() {
    if (_wakeRestartQueued) return;
    _wakeRestartQueued = true;
    Future<void>.delayed(const Duration(milliseconds: 500), () async {
      _wakeRestartQueued = false;
      if (mounted && _wakeMode && !_awaitingQuestion && !_busy) {
        await _listenForWakePhrase();
      }
    });
  }

  String _speechErrorMessage(String error) => switch (error) {
    'error_audio' => 'Không truy cập được micro. Hãy kiểm tra quyền micro.',
    'error_network' ||
    'error_network_timeout' => 'Lỗi mạng khi nhận diện giọng nói.',
    'error_no_match' ||
    'error_speech_timeout' => 'Chưa nghe rõ câu hỏi. Hãy thử nói lại.',
    'error_permission' => 'Ứng dụng chưa được cấp quyền micro.',
    _ =>
      'Nhận diện giọng nói gặp lỗi ($error). Bạn có thể nhập câu hỏi bằng chữ.',
  };

  Future<void> _answerQuestion(String question) async {
    if (question.trim().isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      var intent = const IntentParser().parse(question);
      if (intent.action != VoiceIntentAction.ask) {
        await _runAppAction(intent);
        return;
      }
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
      if (mounted) {
        setState(() {
          _busy = false;
          if (_wakeMode) {
            _awaitingQuestion = true;
            _speechStatus = 'Mình đang nghe tiếp. Bạn cứ hỏi nhé.';
          }
        });
        if (_wakeMode) _queueQuestionRestart();
      }
    }
  }

  Future<void> _runAppAction(ParsedVoiceIntent intent) async {
    switch (intent.action) {
      case VoiceIntentAction.openDocuments:
        await _respondAndOpen(
          'Mình mở thư viện tài liệu cho bạn nhé.',
          '/documents/library',
        );
      case VoiceIntentAction.openDocument:
        final repository = ref.read(documentRepositoryProvider);
        if (repository.documents.isEmpty) {
          try {
            await repository.hydrateFromSupabase();
          } catch (_) {
            await repository.hydrateFromCache();
          }
        }
        final target = normalizeVietnamese(intent.target);
        final matches = repository.documents.where((document) {
          final title = normalizeVietnamese(document.title);
          final subject = normalizeVietnamese(document.subject);
          return title.contains(target) || subject.contains(target);
        }).toList();
        if (matches.isEmpty) {
          await _respondAndOpen(
            'Mình chưa thấy tài liệu đó. Mình mở thư viện để bạn chọn nhé.',
            '/documents/library',
          );
          return;
        }
        final document = matches.first;
        await _tts.speak('Mình mở ${document.title} cho bạn nhé.');
        if (!mounted) return;
        await Navigator.of(context).pushNamed<void>(
          '/documents/viewer/${Uri.encodeComponent(document.id)}',
          arguments: document.id,
        );
      case VoiceIntentAction.openQuizzes:
        await _respondAndOpen(
          'Mình mở danh sách quiz của bạn nhé.',
          '/quiz/my-quizzes',
        );
      case VoiceIntentAction.openQuiz:
        final target = normalizeVietnamese(intent.target);
        final quizzes = await QuizService.instance.fetchOwnedQuizzes();
        UserQuizRecord? match;
        for (final quiz in quizzes) {
          if (normalizeVietnamese(quiz.title).contains(target)) {
            match = quiz;
            break;
          }
        }
        if (match != null) {
          await _tts.speak('Mình mở quiz ${match.title} cho bạn nhé.');
          if (!mounted) return;
          await Navigator.of(context).pushNamed<void>(
            '/quiz/play',
            arguments: QuizPlayArguments(
              examId: match.id,
              isTimed: match.mode == QuizMode.exam,
            ),
          );
          return;
        }
        final subjects = QuizService.subjects
            .where((item) => normalizeVietnamese(item.name).contains(target))
            .toList();
        if (subjects.isNotEmpty) {
          final subject = subjects.first;
          final subjectId = subject.id;
          final subjectExams = QuizService.exams
              .where((exam) => exam.subjectId == subjectId)
              .toList();
          if (subjectExams.isNotEmpty) {
            final exam = subjectExams.firstWhere(
              (item) => !item.isCompleted && item.mode == QuizMode.practice,
              orElse: () => subjectExams.first,
            );
            await _tts.speak(
              'Mình mở bài luyện tập ${subject.name}, ${exam.title} cho bạn nhé.',
            );
            if (!mounted) return;
            await Navigator.of(context).pushNamed<void>(
              '/quiz/play',
              arguments: QuizPlayArguments(examId: exam.id, isTimed: false),
            );
            return;
          }
        }
        await _respondAndOpen(
          'Mình chưa tìm thấy quiz đó. Mình mở danh sách quiz để bạn chọn nhé.',
          '/quiz/my-quizzes',
        );
      case VoiceIntentAction.ask:
        return;
    }
  }

  Future<void> _respondAndOpen(String response, String route) async {
    if (mounted) setState(() => _answer = response);
    await _tts.speak(response);
    if (mounted) await Navigator.of(context).pushNamed<void>(route);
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
        const SizedBox(height: 8),
        Center(
          child: OutlinedButton.icon(
            onPressed: _speechAvailable && !_busy ? _toggleWakeMode : null,
            icon: Icon(_wakeMode ? Icons.hearing_disabled : Icons.hearing),
            label: Text(
              _wakeMode ? 'Tắt chờ từ khóa' : 'Chờ “Trợ lý ơi” / “Hey V-STUDY”',
            ),
          ),
        ),
        const SizedBox(height: 10),
        Center(child: Text(_speechStatus, textAlign: TextAlign.center)),
        if (_speechError != null) ...[
          const SizedBox(height: 6),
          Center(
            child: Text(
              _speechError!,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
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
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: _busy ? null : () => _answerQuestion(_transcript),
              icon: const Icon(Icons.search),
              label: const Text('Tra cứu lại'),
            ),
          ),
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
