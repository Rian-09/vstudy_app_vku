import 'package:flutter_application_1/core/widgets/auth_widgets.dart';
import 'package:flutter_application_1/features/auth/presentation/providers/auth_providers.dart';
import 'package:flutter_application_1/features/documents/data/models/document.dart';
import 'package:flutter_application_1/features/progress/data/datasources/stats_service.dart';
import 'package:flutter_application_1/features/progress/data/datasources/study_session_service.dart';
import 'package:flutter_application_1/features/quiz/data/datasources/quiz_service.dart';
import 'package:flutter_application_1/features/schedule/data/models/calendar_event.dart';
import 'package:flutter_application_1/features/schedule/presentation/providers/schedule_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'home_data.dart';
import 'home_widgets.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, this.onSetGoal, this.onStartQuiz});

  final VoidCallback? onSetGoal;
  final VoidCallback? onStartQuiz;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    // The event form is opened on the app navigator, which can be outside
    // MainShell's nested ProviderScope. Reload when returning to Home so the
    // dashboard always reflects the latest schedule from the active source.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(scheduleControllerProvider.notifier).load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final user = authState.valueOrNull;
    if (user == null) {
      return AuthBackground(
        child: Center(
          child: Text(
            authState.isLoading
                ? 'Đang tải hồ sơ...'
                : authState.error?.toString() ??
                      'Không tìm thấy hồ sơ người dùng.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final userName = user.fullName.trim();
    final scheduleState = ref.watch(scheduleControllerProvider);

    return AuthBackground(
      child: SafeArea(
        child: AnimatedBuilder(
          animation: Listenable.merge([
            QuizService.instance,
            DocumentRepository.instance,
            StudySessionService.instance,
            StatsService.instance,
          ]),
          builder: (context, _) {
            final stats = StatsService.instance;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 47, 16, 80),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 17, right: 16),
                    child: GreetingHeader(
                      userName: userName,
                      avatarAsset:
                          user.avatarUrl ??
                          'assets/images/home/home_avatar.png',
                      onAvatarTap: _openProfile,
                    ),
                  ),
                  const SizedBox(height: 31),
                  StudyProgressCard(
                    completedMinutes: stats.studyMinutesForDate(DateTime.now()),
                    goalMinutes: stats.dailyGoalMinutes,
                    hasGoal: stats.hasDailyGoal,
                    onQuizTap: stats.hasDailyGoal
                        ? (widget.onStartQuiz ?? () {})
                        : (widget.onSetGoal ?? () {}),
                  ),
                  if (stats.hasPendingSync) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Một số dữ liệu học tập đang chờ đồng bộ.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF554336)),
                    ),
                  ],
                  if (stats.remoteDataError != null ||
                      stats.goalLoadError != null ||
                      stats.syncError != null) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Không thể tải hoặc đồng bộ dữ liệu học tập. Kiểm tra kết nối rồi thử lại.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.red),
                    ),
                  ],
                  const SizedBox(height: 50),
                  QuickAccessList(
                    items: _quickAccessItems(),
                    onItemTap: _openQuickAccessItem,
                  ),
                  const SizedBox(height: 21),
                  const AiSuggestionBanner(),
                  const SizedBox(height: 30),
                  WeeklyChart(
                    values: stats.activityWeekDays
                        .map((day) => day.minutes / 60)
                        .toList(growable: false),
                    onDetailsTap: () => Navigator.of(context).pushNamed<void>(
                      '/activity-duration',
                      arguments: DateTime.now(),
                    ),
                  ),
                  const SizedBox(height: 26),
                  UpcomingDeadlines(
                    items: _upcomingItems(
                      scheduleState.valueOrNull ?? const [],
                    ),
                    onSeeAllTap: () => Navigator.of(
                      context,
                      rootNavigator: true,
                    ).pushNamed<void>('/calendar'),
                    emptyMessage: scheduleState.isLoading
                        ? 'Đang tải lịch của bạn…'
                        : scheduleState.hasError
                        ? 'Không tải được lịch. Vui lòng thử lại.'
                        : 'Chưa có lịch sắp đến.',
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  List<QuickAccessItem> _quickAccessItems() {
    final quiz = QuizService.instance;
    final documents = DocumentRepository.instance;
    final items = <QuickAccessItem>[];
    final activeExam = quiz.activeExam;
    if (activeExam != null && quiz.lastResult == null) {
      final subject = quiz.subjectById(activeExam.subjectId);
      final answered = quiz.answers.where((answer) => answer != null).length;
      items.add(
        QuickAccessItem(
          category: 'Quiz',
          title: subject?.name ?? activeExam.title,
          detail:
              '${activeExam.chapterTitle} · Câu $answered/${activeExam.questions.length}',
          categoryColor: const Color(0xFFFFE062),
          categoryTextColor: const Color(0xFF340D6E),
          progressColor: const Color(0xFFF4D87F),
          progress: activeExam.questions.isEmpty
              ? 0
              : answered / activeExam.questions.length,
          illustrationAsset: 'assets/images/home/quick_quiz_illustration.png',
          examId: activeExam.id,
          updatedAt: quiz.resumeUpdatedAt ?? quiz.startedAt ?? DateTime.now(),
        ),
      );
    }
    items.addAll(
      documents.continueReadingDocuments
          .map(_documentItem)
          .where(
            (item) => !items.any(
              (existing) => existing.documentId == item.documentId,
            ),
          ),
    );
    if (items.isNotEmpty) return selectRecentQuickAccessItems(items);

    final recentDocuments = documents.recentlyReadDocuments;
    final recentResults = QuizService.recentResults;
    final recentQuiz = recentResults.isEmpty
        ? null
        : recentResults.reduce(
            (a, b) => a.completedAt.isAfter(b.completedAt) ? a : b,
          );
    final latestDocument = recentDocuments.isEmpty
        ? null
        : recentDocuments.first;
    final latestDocumentAt = latestDocument == null
        ? null
        : _parseDocumentDate(latestDocument.updatedAt);
    if (recentQuiz != null &&
        (latestDocumentAt == null ||
            recentQuiz.completedAt.isAfter(latestDocumentAt))) {
      final exam = quiz.examById(recentQuiz.examId);
      return [
        QuickAccessItem(
          category: 'Quiz',
          title: exam?.title ?? 'Bài quiz đã làm',
          detail: 'Đã hoàn thành · ${recentQuiz.score.round()}%',
          categoryColor: const Color(0xFFFFE062),
          categoryTextColor: const Color(0xFF340D6E),
          progressColor: const Color(0xFFF4D87F),
          progress: 1,
          illustrationAsset: 'assets/images/home/quick_quiz_illustration.png',
          examId: recentQuiz.examId,
          quizResult: recentQuiz,
          updatedAt: recentQuiz.completedAt,
        ),
      ];
    }
    if (recentDocuments.isNotEmpty) {
      return selectRecentQuickAccessItems(recentDocuments.map(_documentItem));
    }

    return [
      for (final StudyDocument document in popularHomeDocuments(
        documents.documents,
      ))
        _documentRecommendation(document),
    ];
  }

  QuickAccessItem _documentItem(StudyDocument document) => QuickAccessItem(
    category: 'Tài liệu',
    title: document.title,
    detail: '${document.type} · ${document.pages} trang',
    categoryColor: const Color(0xFF8CA5E2),
    categoryTextColor: const Color(0xFF0D0223),
    progressColor: const Color(0xFF9EB3E6),
    progress: document.progress,
    illustrationAsset: 'assets/images/home/quick_document_illustration.png',
    documentId: document.id,
    updatedAt: document.lastReadAt ?? _parseDocumentDate(document.updatedAt),
  );

  QuickAccessItem _documentRecommendation(StudyDocument document) =>
      _documentItem(document).copyWithRecommendation();

  void _openQuickAccessItem(QuickAccessItem item) {
    if (item.quizResult != null) {
      Navigator.of(
        context,
        rootNavigator: true,
      ).pushNamed<void>('/quiz/result', arguments: item.quizResult);
      return;
    }
    if (item.category == 'Tài liệu' && item.documentId != null) {
      Navigator.of(
        context,
        rootNavigator: true,
      ).pushNamed<void>('/documents/viewer', arguments: item.documentId);
      return;
    }
    if (item.category == 'Quiz') {
      if (item.examId != null) {
        Navigator.of(
          context,
          rootNavigator: true,
        ).pushNamed<void>('/quiz/play', arguments: item.examId);
      } else {
        widget.onStartQuiz?.call();
      }
      return;
    }
    _showMessage(context, item.title);
  }

  DateTime? _parseDocumentDate(String value) {
    final parts = value.split('/');
    if (parts.length != 3) return null;
    final day = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final year = int.tryParse(parts[2]);
    if (day == null || month == null || year == null) return null;
    return DateTime(year, month, day);
  }

  List<DeadlineItem> _upcomingItems(List<CalendarEvent> events) {
    final now = DateTime.now();
    final upcoming = selectHomeUpcomingEvents(events, now: now);
    return <DeadlineItem>[
      for (final CalendarEvent event in upcoming)
        (() {
          final remaining = event.startsAt.difference(now);
          final hours = remaining.inHours;
          final today = DateTime(now.year, now.month, now.day);
          final dateOnly = DateTime(
            event.date.year,
            event.date.month,
            event.date.day,
          );
          final days = dateOnly.difference(today).inDays;
          final dateLabel = days == 0
              ? 'Hôm nay'
              : days == 1
              ? 'Ngày mai'
              : '${event.date.day.toString().padLeft(2, '0')}/${event.date.month.toString().padLeft(2, '0')}';
          final isDeadline = event.type == CalendarEventType.deadline;
          return DeadlineItem(
            title: event.title,
            schedule:
                '$dateLabel ${formatCalendarTime(event.startTime)} - ${formatCalendarTime(event.endTime)}',
            tag: isDeadline ? 'Deadline' : 'Lịch học',
            remaining: hours > 0
                ? 'Còn ${hours}h'
                : 'Còn ${remaining.inMinutes}p',
            color: isDeadline
                ? const Color(0xFFFB2323)
                : const Color(0xFF1F2A44),
            tagColor: isDeadline
                ? const Color(0xFF880E0E)
                : const Color(0xFF731647),
            remainingColor: isDeadline
                ? const Color(0xFFCF0909)
                : const Color(0xB31F2A44),
          );
        })(),
    ];
  }

  Future<void> _openProfile() async {
    await Navigator.of(context).pushNamed<void>('/profile');
    if (mounted) setState(() {});
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }
}
