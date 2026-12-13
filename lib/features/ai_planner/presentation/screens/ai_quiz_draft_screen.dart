import 'package:material_ui/material_ui.dart';

import 'package:flutter_application_1/core/widgets/auth_widgets.dart';
import 'package:flutter_application_1/features/ai_planner/data/models/ai_models.dart';
import 'package:flutter_application_1/features/ai_planner/presentation/screens/ai_create_test_screen.dart';
import 'package:flutter_application_1/features/ai_planner/presentation/widgets/ai_widgets.dart';
import 'package:flutter_application_1/features/quiz/data/datasources/quiz_service.dart';
import 'package:flutter_application_1/features/quiz/data/models/quiz_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AiQuizDraftScreen extends StatefulWidget {
  const AiQuizDraftScreen({required this.draft, super.key});

  final AiQuizDraft draft;

  @override
  State<AiQuizDraftScreen> createState() => _AiQuizDraftScreenState();
}

class _AiQuizDraftScreenState extends State<AiQuizDraftScreen> {
  late final List<TextEditingController> _questionControllers;
  late final List<List<TextEditingController>> _optionControllers;
  late final List<TextEditingController> _explanationControllers;
  late final List<int> _correctIndexes;

  @override
  void initState() {
    super.initState();
    _questionControllers = widget.draft.questions
        .map((question) => TextEditingController(text: question.question))
        .toList();
    _optionControllers = widget.draft.questions
        .map(
          (question) => question.options
              .map((option) => TextEditingController(text: option))
              .toList(),
        )
        .toList();
    _explanationControllers = widget.draft.questions
        .map((question) => TextEditingController(text: question.explanation))
        .toList();
    _correctIndexes = widget.draft.questions
        .map((question) => question.correctIndex)
        .toList();
  }

  @override
  void dispose() {
    for (final controller in _questionControllers) {
      controller.dispose();
    }
    for (final list in _optionControllers) {
      for (final controller in list) {
        controller.dispose();
      }
    }
    for (final controller in _explanationControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _startQuiz() {
    if (_questionControllers.any(
          (controller) => controller.text.trim().isEmpty,
        ) ||
        _optionControllers.any(
          (options) =>
              options.any((controller) => controller.text.trim().isEmpty),
        )) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hãy nhập đầy đủ câu hỏi và bốn lựa chọn.'),
        ),
      );
      return;
    }
    final questions = List.generate(widget.draft.questions.length, (index) {
      return Question(
        id: 'draft-$index',
        examId: 'draft',
        topic: widget.draft.sourceName,
        chapterTitle: widget.draft.sourceName,
        text: _questionControllers[index].text.trim(),
        options: _optionControllers[index]
            .map((controller) => controller.text.trim())
            .toList(growable: false),
        correctIndex: _correctIndexes[index],
        explanation: _explanationControllers[index].text.trim(),
      );
    });
    final examId = QuizService.instance.registerAiDraft(
      title: widget.draft.title,
      sourceName: widget.draft.sourceName,
      questions: questions,
    );
    Navigator.of(context).pushReplacementNamed<void, void>(
      '/ai-quiz-play',
      arguments: AiPlayArgs(examId: examId, timed: false),
    );
  }

  Future<void> _savePrivateQuiz() async {
    if (_questionControllers.any((controller) => controller.text.trim().isEmpty) ||
        _optionControllers.any((options) => options.any((item) => item.text.trim().isEmpty))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hãy nhập đầy đủ câu hỏi và bốn lựa chọn.')),
      );
      return;
    }
    try {
      String? subjectId;
      final sourceId = widget.draft.sourceDocumentId;
      if (sourceId != null) {
        final row = await Supabase.instance.client
            .from('documents').select('subject_id').eq('id', sourceId).maybeSingle();
        subjectId = row?['subject_id'] as String?;
      }
      subjectId ??= (await Supabase.instance.client
          .from('subjects').select('id').eq('is_active', true).order('name').limit(1))
          .firstOrNull?['id'] as String?;
      if (subjectId == null) throw StateError('Không tìm thấy môn học đang hoạt động.');
      final questions = List.generate(widget.draft.questions.length, (index) => <String, Object?>{
        'questionText': _questionControllers[index].text.trim(),
        'options': _optionControllers[index].map((item) => item.text.trim()).toList(),
        'correctIndex': _correctIndexes[index],
        'explanation': _explanationControllers[index].text.trim(),
      });
      await QuizService.instance.saveUserQuiz(
        subjectId: subjectId,
        title: widget.draft.title,
        durationMinutes: 30,
        mode: QuizMode.practice,
        sourceType: sourceId == null ? 'uploaded' : 'favorite_document',
        sourceDocumentId: sourceId,
        questions: questions,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã lưu đề riêng tư vào thư viện.')));
      Navigator.of(context, rootNavigator: true).pushNamed('/quiz/my-quizzes');
    } on Object catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Không lưu được đề: $error')));
    }
  }

  @override
  Widget build(BuildContext context) => AuthBackground(
    child: SafeArea(
      child: Column(
        children: [
          AiScreenHeader(
            title: 'Xem lại đề ôn',
            subtitle: 'Nguồn: ${widget.draft.sourceName}',
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
              itemCount: widget.draft.questions.length,
              itemBuilder: (context, index) {
                return Card(
                  margin: const EdgeInsets.only(bottom: 14),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Câu ${index + 1}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        TextField(
                          controller: _questionControllers[index],
                          maxLines: null,
                          decoration: const InputDecoration(
                            labelText: 'Câu hỏi',
                          ),
                        ),
                        for (var option = 0; option < 4; option++)
                          Row(
                            children: [
                              IconButton(
                                tooltip: 'Chọn làm đáp án đúng',
                                onPressed: () => setState(
                                  () => _correctIndexes[index] = option,
                                ),
                                icon: Icon(
                                  _correctIndexes[index] == option
                                      ? Icons.radio_button_checked
                                      : Icons.radio_button_unchecked,
                                  color: aiNavy,
                                ),
                              ),
                              Expanded(
                                child: TextField(
                                  controller: _optionControllers[index][option],
                                  decoration: InputDecoration(
                                    labelText:
                                        'Lựa chọn ${String.fromCharCode(65 + option)}${option == _correctIndexes[index] ? ' · Đáp án đúng' : ''}',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        TextField(
                          controller: _explanationControllers[index],
                          maxLines: null,
                          decoration: const InputDecoration(
                            labelText: 'Giải thích',
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
            child: Column(
              children: [
                PrimaryButton(
                  label: 'Lưu đề riêng tư',
                  onPressed: _savePrivateQuiz,
                  height: 52,
                  borderRadius: 24,
                  showArrow: false,
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: _startQuiz, child: const Text('Xác nhận và bắt đầu làm')),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
