import 'package:flutter_application_1/core/presentation/main_shell.dart';
import 'package:flutter_application_1/core/widgets/auth_widgets.dart';
import 'package:flutter_application_1/features/ai_planner/data/models/ai_models.dart';
import 'package:flutter_application_1/features/ai_planner/presentation/widgets/ai_widgets.dart';
import 'package:flutter_application_1/features/quiz/data/models/quiz_models.dart';
import 'package:flutter_application_1/features/quiz/presentation/screens/quiz_chart_screen.dart';
import 'package:flutter_application_1/features/quiz/presentation/screens/quiz_play_screen.dart';
import 'package:flutter_application_1/features/quiz/presentation/screens/quiz_result_screen.dart';
import 'package:flutter_application_1/features/quiz/presentation/screens/quiz_review_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'ai_chat_screen.dart';
import 'ai_create_test_screen.dart';
import 'ai_pick_documents_screen.dart';
import 'ai_quiz_draft_screen.dart';
import 'ai_roadmap_screen.dart';
import 'ai_summary_screen.dart';

class AiNavigationHost extends StatelessWidget {
  const AiNavigationHost({super.key, this.shellArgs});

  final MainShellNavigationArgs? shellArgs;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: Navigator(
      initialRoute: '/',
      onGenerateRoute: (settings) {
        final page = switch (settings.name) {
          '/' => AiHomeScreen(shellArgs: shellArgs),
          '/chat' => AiChatScreen(initialChatId: settings.arguments as String?),
          '/pick-documents' => const AiPickDocumentsScreen(),
          '/summary' => AiSummaryScreen(
            request: settings.arguments as AiSummaryRequest,
          ),
          '/summary-saved' => AiSummaryScreen(
            summaryId: settings.arguments as String,
          ),
          '/create-test' => const AiCreateTestScreen(),
          '/ai-quiz-draft' => AiQuizDraftScreen(
            draft: settings.arguments as AiQuizDraft,
          ),
          '/roadmap' => AiRoadmapScreen(
            initialRoadmapId: settings.arguments as String?,
          ),
          '/ai-quiz-play' => _quizPage(settings),
          '/quiz/result' => QuizResultScreen(
            result: settings.arguments as QuizResult,
          ),
          '/review' => QuizReviewScreen(
            result: settings.arguments as QuizResult,
          ),
          '/chart' => QuizChartScreen(result: settings.arguments as QuizResult),
          _ => const AiHomeScreen(),
        };
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => page,
        );
      },
    ),
  );

  Widget _quizPage(RouteSettings settings) {
    final args = settings.arguments as AiPlayArgs;
    return QuizPlayScreen(examId: args.examId, isTimed: args.timed);
  }
}

class AiHomeScreen extends StatelessWidget {
  const AiHomeScreen({super.key, this.shellArgs});

  final MainShellNavigationArgs? shellArgs;

  void _open(BuildContext context, String route) =>
      Navigator.of(context).pushNamed<void>(route);

  Future<List<(String, String, String, String?)>>
  _loadRecentActivities() async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return const [];
    try {
      final results = await Future.wait([
        client
            .from('ai_summaries')
            .select('id,source_name,created_at')
            .eq('user_id', userId)
            .order('created_at', ascending: false)
            .limit(10),
        client
            .from('ai_chats')
            .select('id,title,created_at')
            .eq('user_id', userId)
            .order('created_at', ascending: false)
            .limit(10),
        client
            .from('study_roadmaps')
            .select('id,goal,created_at')
            .eq('user_id', userId)
            .order('created_at', ascending: false)
            .limit(10),
      ]);
      final items = <(String, String, String, String?, DateTime)>[];
      for (final row in results[0] as List) {
        final date = DateTime.tryParse(row['created_at']?.toString() ?? '');
        if (date != null) {
          items.add((
            'Tóm tắt · ${row['source_name'] ?? 'Tài liệu'}',
            _relativeDate(date),
            '/summary-saved',
            row['id']?.toString(),
            date,
          ));
        }
      }
      for (final row in results[1] as List) {
        final title = row['title']?.toString() ?? '';
        if (title.isEmpty || title == 'Cuộc trò chuyện mới') continue;
        final date = DateTime.tryParse(row['created_at']?.toString() ?? '');
        if (date != null) {
          items.add((
            'Hỏi đáp · $title',
            _relativeDate(date),
            '/chat',
            row['id']?.toString(),
            date,
          ));
        }
      }
      for (final row in results[2] as List) {
        final date = DateTime.tryParse(row['created_at']?.toString() ?? '');
        if (date != null) {
          items.add((
            'Lộ trình · ${row['goal'] ?? 'Kế hoạch học'}',
            _relativeDate(date),
            '/roadmap',
            row['id']?.toString(),
            date,
          ));
        }
      }
      items.sort((a, b) => b.$5.compareTo(a.$5));
      return items
          .take(4)
          .map((item) => (item.$1, item.$2, item.$3, item.$4))
          .toList();
    } on Object {
      return const [];
    }
  }

  String _relativeDate(DateTime date) {
    final elapsed = DateTime.now().difference(date.toLocal());
    if (elapsed.inMinutes < 1) return 'Vừa xong';
    if (elapsed.inHours < 1) return '${elapsed.inMinutes} phút trước';
    if (elapsed.inDays < 1) return '${elapsed.inHours} giờ trước';
    if (elapsed.inDays == 1) return 'Hôm qua';
    return '${date.toLocal().day}/${date.toLocal().month}/${date.toLocal().year}';
  }

  @override
  Widget build(BuildContext context) => AuthBackground(
    child: SafeArea(
      child: Column(
        children: [
          const AiScreenHeader(
            title: 'Trợ lý V-Study',
            subtitle: 'Hỏi, tóm tắt, tạo đề từ tài liệu',
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 80),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 132,
                    margin: const EdgeInsets.symmetric(horizontal: 9),
                    padding: const EdgeInsets.fromLTRB(20, 17, 18, 14),
                    decoration: BoxDecoration(
                      color: aiNavy,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Stack(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Hôm nay ôn gì nào?',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 21,
                                height: 26 / 21,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Chọn tài liệu và để AI giúp bạn ôn nhanh hơn.',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 11,
                                color: Color(0xFFD8DCE7),
                              ),
                            ),
                            const Spacer(),
                            SizedBox(
                              height: 30,
                              child: FilledButton(
                                onPressed: () =>
                                    _open(context, '/pick-documents'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: aiGold,
                                  foregroundColor: aiNavy,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 15,
                                  ),
                                  shape: const StadiumBorder(),
                                  textStyle: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                child: const Text('Chọn tài liệu'),
                              ),
                            ),
                          ],
                        ),
                        const Positioned(
                          right: 10,
                          bottom: 20,
                          child: Icon(
                            Icons.auto_awesome,
                            size: 52,
                            color: aiGold,
                          ),
                        ),
                        const Positioned(
                          right: 0,
                          top: 39,
                          child: Icon(Icons.add, size: 28, color: aiGold),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 25),
                  const Padding(
                    padding: EdgeInsets.only(left: 7),
                    child: AiSectionTitle('Công cụ AI'),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        AiToolCard(
                          iconAsset: 'assets/images/ai/tool_summary.svg',
                          label: 'Tóm tắt',
                          onTap: () => _open(context, '/pick-documents'),
                        ),
                        AiToolCard(
                          iconAsset: 'assets/images/ai/tool_question.svg',
                          iconBackgroundColor: const Color(0xFFC8CFDF),
                          label: 'Hỏi đáp',
                          onTap: () => _open(context, '/chat'),
                        ),
                        AiToolCard(
                          iconLabel: 'DOC',
                          iconBackgroundAsset: 'assets/images/ai/tool_test.svg',
                          label: 'Tạo đề ôn',
                          goldIcon: true,
                          onTap: () => _open(context, '/create-test'),
                        ),
                        AiToolCard(
                          iconAsset: 'assets/images/ai/tool_roadmap.svg',
                          iconBackgroundColor: const Color(0xFFC8CFDF),
                          label: 'Lộ trình',
                          onTap: () => _open(context, '/roadmap'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 25),
                  FutureBuilder<List<(String, String, String, String?)>>(
                    future: _loadRecentActivities(),
                    builder: (context, snapshot) {
                      final recent =
                          snapshot.data ??
                          const <(String, String, String, String?)>[];
                      if (recent.isEmpty) return const SizedBox.shrink();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(left: 7),
                            child: AiSectionTitle('Gần đây'),
                          ),
                          const SizedBox(height: 12),
                          for (final item in recent)
                            AiSuggestionTile(
                              title: item.$1,
                              subtitle: item.$2,
                              onTap: () => Navigator.of(context)
                                  .pushNamed<void>(item.$3, arguments: item.$4),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          if (shellArgs != null)
            MainShellBottomNavigationBar(
              selectedIndex: shellArgs!.selectedIndex,
              onSelected: (index) {
                shellArgs!.onSelected(index);
                Navigator.of(context, rootNavigator: true).pop();
              },
            ),
        ],
      ),
    ),
  );
}
