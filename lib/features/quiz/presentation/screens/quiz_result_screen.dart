import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flutter_application_1/features/quiz/data/models/quiz_models.dart';
import 'package:flutter_application_1/features/quiz/presentation/providers/quiz_providers.dart';
import 'package:flutter_application_1/core/theme/auth_theme.dart';
import 'package:flutter_application_1/core/widgets/auth_widgets.dart';

class QuizResultScreen extends ConsumerWidget {
  const QuizResultScreen({super.key, required this.result});

  final QuizResult result;

  String _durationLabel() {
    final seconds = result.durationSeconds > 0
        ? result.durationSeconds
        : result.durationMinutes * 60;
    final minutes = seconds ~/ 60;
    final remainder = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:'
        '${remainder.toString().padLeft(2, '0')}';
  }

  void _review(BuildContext context) {
    Navigator.of(context).pushNamed<void>('/review', arguments: result);
  }

  void _chart(BuildContext context) {
    Navigator.of(context).pushNamed<void>('/chart', arguments: result);
  }

  void _retry(BuildContext context) {
    Navigator.of(context).pushReplacementNamed<void, void>(
      '/play',
      arguments: QuizPlayArguments(examId: result.examId),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quiz = ref.read(quizUseCasesProvider);
    final exam = quiz.examById(result.examId);
    final subject = exam == null
        ? null
        : quiz.subjectById(exam.subjectId);
    final percent = result.score.round();
    final performance = percent >= 85
        ? 'Xuất sắc'
        : percent >= 70
        ? 'Khá giỏi'
        : percent >= 50
        ? 'Đạt'
        : 'Cần cố gắng';
    final questions = quiz.questionsForExam(result.examId);
    final topics = <String>[];
    for (final question in questions) {
      if (!topics.contains(question.topic)) topics.add(question.topic);
    }
    return AuthBackground(
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(17, 8, 17, 80),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(18, 17, 18, 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFC914),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  children: [
                    Text(
                      '${subject?.name ?? 'Bài thi'}  ${exam?.chapterTitle ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AuthColors.navy,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _ScoreGauge(percent: percent),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          performance,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 16,
                            height: 22 / 16,
                            fontWeight: FontWeight.w700,
                            color: AuthColors.navy,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Image.asset(
                          'assets/images/quiz/result_celebration.png',
                          width: 30,
                          height: 30,
                          fit: BoxFit.contain,
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '+ ${result.correctCount * 10} điểm',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        height: 17 / 12,
                        color: AuthColors.navy,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _ResultMetric(
                      value: _durationLabel(),
                      label: 'Thời gian',
                      color: AuthColors.navy,
                      icon: Icons.timer_outlined,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ResultMetric(
                      value: '${result.correctCount}',
                      label: 'Câu đúng',
                      color: const Color(0xFF3F7358),
                      icon: Icons.check_circle_outline,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ResultMetric(
                      value: '${result.wrongCount + result.skippedCount}',
                      label: 'Sai',
                      color: const Color(0xFFDB4040),
                      icon: Icons.cancel_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x35DFA841),
                      offset: Offset(3, 5),
                      blurRadius: 9,
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Phân tích theo chủ đề',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AuthColors.navy,
                            ),
                          ),
                        ),
                        Text(
                          exam?.chapterTitle ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10,
                            color: Color(0xFFDFA841),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (topics.isEmpty)
                      const Text(
                        'Lượt làm này chưa có dữ liệu phân tích theo chủ đề.',
                        style: TextStyle(fontSize: 11, color: Color(0xFF7D899F)),
                      ),
                    for (var index = 0; index < topics.length; index++) ...[
                      if (index > 0) const SizedBox(height: 12),
                      _TopicResultBar(
                        title: topics[index],
                        correct: result.topicCorrectCounts[topics[index]] ?? 0,
                        total: result.topicTotalCounts[topics[index]] ?? 0,
                        gold: index == 1,
                      ),
                    ],
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFBF1D3),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.auto_awesome,
                            color: Color(0xFF8A6A0A),
                            size: 18,
                          ),
                          SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Gợi ý AI',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF8A6A0A),
                                  ),
                                ),
                                Text(
                                  'Ôn lại các chủ đề còn sai để tiến bộ hơn.',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 9,
                                    height: 13 / 9,
                                    color: AuthColors.navy,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _review(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AuthColors.text,
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: Color(0xFFD7DCE5)),
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Xem câu sai'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => _retry(context),
                      style: FilledButton.styleFrom(
                        foregroundColor: Colors.white,
                        backgroundColor: AuthColors.navy,
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Làm lại'),
                    ),
                  ),
                ],
              ),
              Center(
                child: TextButton.icon(
                  onPressed: () => _chart(context),
                  icon: const Icon(Icons.bar_chart_outlined, size: 18),
                  label: const Text('Xem biểu đồ'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScoreGauge extends StatelessWidget {
  const _ScoreGauge({required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 102,
      height: 102,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 94,
            height: 94,
            child: CircularProgressIndicator(
              value: percent / 100,
              strokeWidth: 9,
              strokeCap: StrokeCap.round,
              backgroundColor: const Color(0xFFE7E3D8),
              color: AuthColors.navy,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$percent%', style: const TextStyle(fontFamily: 'Inter', fontSize: 22, fontWeight: FontWeight.w800, color: AuthColors.navy)),
            ],
          ),
        ],
      ),
    );
  }
}

class _ResultMetric extends StatelessWidget {
  const _ResultMetric({
    required this.value,
    required this.label,
    required this.color,
    required this.icon,
  });

  final String value;
  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 75,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 17,
              height: 22 / 17,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          Icon(icon, size: 16, color: color),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 10,
              color: color.withValues(alpha: .8),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopicResultBar extends StatelessWidget {
  const _TopicResultBar({
    required this.title,
    required this.correct,
    required this.total,
    required this.gold,
  });

  final String title;
  final int correct;
  final int total;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final progress = total == 0 ? 0.0 : correct / total;
    final baseColor = gold ? const Color(0xFFDFA841) : AuthColors.navy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: AuthColors.text,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$correct/$total',
              style: const TextStyle(fontSize: 10, color: Color(0xFF7D899F)),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            backgroundColor: baseColor.withValues(alpha: .22),
            color: baseColor,
          ),
        ),
      ],
    );
  }
}
