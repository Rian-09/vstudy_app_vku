import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flutter_application_1/features/quiz/data/models/quiz_models.dart';
import 'package:flutter_application_1/features/quiz/data/datasources/quiz_service.dart';
import 'package:flutter_application_1/features/quiz/presentation/providers/quiz_providers.dart';
import 'package:flutter_application_1/core/theme/auth_theme.dart';
import 'package:flutter_application_1/core/widgets/auth_widgets.dart';
import 'exam_detail_screen.dart';
import 'quiz_chart_screen.dart';
import 'quiz_play_screen.dart';
import 'quiz_result_screen.dart';
import 'subject_quiz_screen.dart';
import 'quiz_review_screen.dart';
import 'package:flutter_application_1/features/quiz/presentation/widgets/quiz_widgets.dart';

class QuizNavigationHost extends StatelessWidget {
  const QuizNavigationHost({super.key});

  @override
  Widget build(BuildContext context) {
    return Navigator(
      initialRoute: '/',
      onGenerateRoute: (settings) {
        final page = switch (settings.name) {
          '/' => const QuizHomeScreen(),
          '/subject' => SubjectQuizScreen(
            subjectId: settings.arguments as String? ?? 'philosophy',
          ),
          '/exam' => ExamDetailScreen(
            examId: settings.arguments as String? ?? '',
          ),
          '/play' => _playPage(settings),
          '/quiz/result' => QuizResultScreen(
            result: settings.arguments as QuizResult,
          ),
          '/review' => QuizReviewScreen(
            result: settings.arguments as QuizResult,
          ),
          '/chart' => QuizChartScreen(result: settings.arguments as QuizResult),
          _ => const QuizHomeScreen(),
        };
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (context) => page,
        );
      },
    );
  }

  Widget _playPage(RouteSettings settings) {
    final arguments = settings.arguments;
    final playArguments = arguments is QuizPlayArguments
        ? arguments
        : QuizPlayArguments(examId: arguments as String? ?? '');
    return QuizPlayScreen(
      examId: playArguments.examId,
      isTimed: playArguments.isTimed,
    );
  }
}

enum _QuizFilter { all, practice, exams, wrong }

class QuizHomeScreen extends ConsumerStatefulWidget {
  const QuizHomeScreen({super.key});

  @override
  ConsumerState<QuizHomeScreen> createState() => _QuizHomeScreenState();
}

class _QuizHomeScreenState extends ConsumerState<QuizHomeScreen> {
  _QuizFilter _filter = _QuizFilter.all;

  static const _filterLabels = {
    _QuizFilter.all: 'Tất cả',
    _QuizFilter.practice: 'Luyện tập',
    _QuizFilter.exams: 'Đề thi',
    _QuizFilter.wrong: 'Câu sai (2)',
  };

  void _openSubject(Subject subject) {
    Navigator.of(context).pushNamed<void>('/subject', arguments: subject.id);
  }

  void _openResult(QuizResult result) {
    Navigator.of(context).pushNamed<void>('/quiz/result', arguments: result);
  }

  @override
  Widget build(BuildContext context) {
    final quiz = ref.read(quizUseCasesProvider);
    final isOnline = ref.watch(quizNetworkStatusProvider);
    final pendingAttempts = ref.watch(quizPendingAttemptsProvider);
    final syncError = ref.watch(quizSyncErrorProvider);
    final subjects = quiz.subjects;
    final wrongQuestions = subjects
        .expand((subject) => quiz.wrongQuestionsForSubject(subject.id))
        .toList(growable: false);

    return AuthBackground(
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(13, 12, 13, 82),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isOnline == false ||
                  pendingAttempts > 0 ||
                  syncError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF3D6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.cloud_upload_outlined,
                          size: 18,
                          color: Color(0xFF8A5A00),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            syncError ??
                                (isOnline == false
                                    ? 'Ngoại tuyến. Kết quả quiz sẽ đồng bộ khi có mạng.'
                                    : '$pendingAttempts kết quả đang chờ đồng bộ.'),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF684700),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'QUIZZ',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 28,
                        height: 36 / 28,
                        fontWeight: FontWeight.w800,
                        color: AuthColors.navy,
                      ),
                    ),
                  ),
                  SvgPicture.asset(
                    'assets/images/quiz/quiz_sparkle.svg',
                    width: 30,
                    height: 30,
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.only(left: 2),
                child: Text(
                  'Luyện tập mỗi ngày, nhớ lâu hơn!',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    color: Colors.black,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const QuizProgressCard(
                percent: 60,
                completedLessons: 3,
                totalLessons: 5,
              ),
              const SizedBox(height: 26),
              SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _QuizFilter.values.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final filter = _QuizFilter.values[index];
                    final selected = _filter == filter;
                    return _QuizFilterChip(
                      label: _filterLabels[filter]!,
                      selected: selected,
                      onTap: () => setState(() => _filter = filter),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              if (_filter == _QuizFilter.all ||
                  _filter == _QuizFilter.practice) ...[
                const Padding(
                  padding: EdgeInsets.only(left: 7, bottom: 10),
                  child: Text(
                    'Môn học',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AuthColors.navy,
                    ),
                  ),
                ),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: subjects.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisExtent: 106,
                    crossAxisSpacing: 9,
                    mainAxisSpacing: 9,
                  ),
                  itemBuilder: (context, index) => SubjectTile(
                    subject: subjects[index],
                    onTap: () => _openSubject(subjects[index]),
                  ),
                ),
              ],
              if (_filter == _QuizFilter.all ||
                  _filter == _QuizFilter.exams) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(7, 18, 7, 9),
                  child: Text(
                    'Kết quả gần đây',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      height: 20 / 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF213A65),
                    ),
                  ),
                ),
                AnimatedBuilder(
                  animation: QuizService.instance,
                  builder: (context, _) {
                    final results = quiz.recentResults;
                    return Column(
                      children: [
                        for (var index = 0; index < results.length; index++) ...[
                          if (index > 0) const SizedBox(height: 8),
                          Builder(
                            builder: (context) {
                              final result = results[index];
                              final exam = quiz.examById(result.examId);
                              if (exam == null) return const SizedBox.shrink();
                              return ExamTile(
                                exam: exam,
                                result: result,
                                onTap: () => _openResult(result),
                              );
                            },
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ],
              if (_filter == _QuizFilter.wrong) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(7, 4, 7, 10),
                  child: Text(
                    'Câu hỏi cần ôn lại',
                    style: AuthTextStyles.label,
                  ),
                ),
                for (final question in wrongQuestions) ...[
                  WrongQuestionTile(question: question),
                  const SizedBox(height: 9),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _QuizFilterChip extends StatelessWidget {
  const _QuizFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AuthColors.navy : Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                color: selected ? Colors.white : AuthColors.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
