import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/auth_widgets.dart';
import '../../../schedule/data/models/calendar_event.dart';
import '../../../schedule/presentation/providers/schedule_providers.dart';
import '../../../quiz/presentation/providers/quiz_providers.dart';
import '../../domain/entities/ai_study_plan.dart';
import '../../data/models/ai_models.dart';
import '../providers/ai_planner_providers.dart';
import '../widgets/ai_widgets.dart';
import 'ai_create_test_screen.dart';
import 'package:uuid/uuid.dart';

class AiRoadmapScreen extends ConsumerStatefulWidget {
  const AiRoadmapScreen({super.key});

  @override
  ConsumerState<AiRoadmapScreen> createState() => _AiRoadmapScreenState();
}

class _AiRoadmapScreenState extends ConsumerState<AiRoadmapScreen> {
  AiStudyPlanDelivery? _delivery;
  Object? _loadError;
  DateTime _selectedDate = DateTime.now();
  bool _isLoading = true;
  final Set<String> _completedTasks = {};
  final Set<String> _addedTasks = {};

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_loadPlan);
  }

  Future<void> _loadPlan() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final delivery = await ref
          .read(generateAiStudyPlanUseCaseProvider)
          .call();
      if (!mounted) return;
      setState(() {
        _delivery = delivery;
        _isLoading = false;
        _selectedDate = _dateOnly(DateTime.now());
        _completedTasks.clear();
        _addedTasks.clear();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AuthBackground(
    child: SafeArea(
      child: Column(
        children: [
          const AiScreenHeader(
            title: 'Lộ trình ôn tập',
            subtitle: 'AI lập theo lịch học của bạn',
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 80),
              child: _buildContent(),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildContent() {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.only(top: 36),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_loadError != null) {
      return _stateCard(
        icon: Icons.error_outline,
        message: 'Không thể tải lộ trình: $_loadError',
        action: 'Thử lại',
        onPressed: _loadPlan,
      );
    }
    final delivery = _delivery;
    if (delivery == null) {
      return _stateCard(
        icon: Icons.event_note,
        message: 'Chưa có lộ trình học tập.',
        action: 'Tạo lộ trình',
        onPressed: _loadPlan,
      );
    }

    final plan = delivery.plan;
    final allTasks = [
      for (final day in plan.dailyPlan)
        for (var index = 0; index < day.items.length; index++)
          _PlannedTask(day: day, task: day.items[index], index: index),
    ];
    final completed = allTasks
        .where((entry) => _completedTasks.contains(_taskKey(entry)))
        .length;
    final nearestDeadline = plan.deadlineAnalysis.isEmpty
        ? null
        : plan.deadlineAnalysis.first;
    final readiness = allTasks.isEmpty
        ? 0
        : (completed * 100 / allTasks.length).round();
    final selectedDay = plan.dailyPlan.where(
      (day) => _sameDate(day.date, _selectedDate),
    );
    final dayPlan = selectedDay.isEmpty ? null : selectedDay.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _loadPlan,
            icon: const Icon(Icons.refresh, size: 17),
            label: const Text('Cập nhật lộ trình'),
            style: TextButton.styleFrom(foregroundColor: aiNavy),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(18, 15, 18, 13),
          decoration: BoxDecoration(
            color: aiNavy,
            borderRadius: BorderRadius.circular(23),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      plan.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        color: Color(0xFFD8DCE7),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 6,
                    ),
                    decoration: const BoxDecoration(
                      color: Color(0xFFC9A227),
                      borderRadius: BorderRadius.all(Radius.circular(15)),
                    ),
                    child: Text(
                      nearestDeadline == null
                          ? '7 ngày'
                          : _dateLabel(nearestDeadline.dueAt),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: aiNavy,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                nearestDeadline == null
                    ? 'Chưa có deadline sắp tới'
                    : 'Hạn gần nhất: ${nearestDeadline.title}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 11),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: readiness / 100,
                  minHeight: 7,
                  backgroundColor: const Color(0xFF46516D),
                  color: aiGold,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                'Đã hoàn thành $completed/${allTasks.length} phiên · $readiness%',
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
        if (delivery.message != null) ...[
          const SizedBox(height: 10),
          _sourceMessage(delivery),
        ],
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 13),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFE7E3D8)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var index = 0; index < 7; index++)
                _day(_dateOnly(DateTime.now().add(Duration(days: index)))),
            ],
          ),
        ),
        const SizedBox(height: 17),
        Text(
          '${_dayName(_selectedDate)} · ${_dateLabel(_selectedDate)}',
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: aiNavy,
          ),
        ),
        const SizedBox(height: 11),
        if (dayPlan == null || dayPlan.items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Text(
              'Không có phiên học được đề xuất cho ngày này.',
              style: TextStyle(color: Color(0xFF8A93AA), fontSize: 12),
            ),
          )
        else
          for (var index = 0; index < dayPlan.items.length; index++) ...[
            _taskTile(AiStudyDay(date: dayPlan.date, items: [dayPlan.items[index]]),
                dayPlan.items[index], index),
            const SizedBox(height: 8),
          ],
        if (plan.deadlineAnalysis.isNotEmpty) ...[
          const SizedBox(height: 8),
          _adviceCard(plan.deadlineAnalysis.first),
        ],
        const SizedBox(height: 22),
        const AiSectionTitle('Quiz đề xuất'),
        const SizedBox(height: 10),
        if (plan.recommendedQuizzes.isEmpty)
          _emptyRecommendation('Chưa có quiz phù hợp trong dữ liệu đã tải.')
        else
          for (final recommendation in plan.recommendedQuizzes)
            _recommendationTile(
              recommendation,
              icon: Icons.quiz_outlined,
              onTap: () => _openQuiz(recommendation.id),
            ),
        const SizedBox(height: 18),
        const AiSectionTitle('Tài liệu phù hợp'),
        const SizedBox(height: 10),
        if (plan.suitableDocuments.isEmpty)
          _emptyRecommendation('Chưa có tài liệu đã tải phù hợp với môn cần ôn.')
        else
          for (final recommendation in plan.suitableDocuments)
            _recommendationTile(
              recommendation,
              icon: Icons.menu_book_outlined,
            ),
        const SizedBox(height: 20),
        PrimaryButton(
          label: 'Bắt đầu ôn tập',
          onPressed: plan.recommendedQuizzes.isEmpty
              ? null
              : () => _openQuiz(plan.recommendedQuizzes.first.id),
          height: 52,
          borderRadius: 24,
          showArrow: false,
          enabledBackgroundColor: const Color(0xFFC9A227),
          enabledForegroundColor: aiNavy,
        ),
      ],
    );
  }

  Widget _day(DateTime date) {
    final active = _sameDate(date, _selectedDate);
    final hasTasks = _delivery?.plan.dailyPlan.any(
          (day) => _sameDate(day.date, date) && day.items.isNotEmpty,
        ) ??
        false;
    return InkWell(
      onTap: () => setState(() => _selectedDate = date),
      borderRadius: BorderRadius.circular(11),
      child: Column(
        children: [
          Text(
            _dayName(date),
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 9,
              color: Color(0xFF8A93AA),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: 36,
            height: 39,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? aiNavy : Colors.white,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: active
                    ? aiGold
                    : hasTasks
                    ? aiNavy.withValues(alpha: 0.3)
                    : const Color(0xFFE7E3D8),
                width: active ? 2 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${date.day}',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : aiNavy,
                  ),
                ),
                if (hasTasks)
                  Container(
                    width: 4,
                    height: 4,
                    decoration: const BoxDecoration(
                      color: aiGold,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _taskTile(AiStudyDay day, AiStudyTask task, int index) {
    final entry = _PlannedTask(day: day, task: task, index: index);
    final key = _taskKey(entry);
    return RoadmapTaskTile(
      task: AiRoadmapTask(
        title: task.title,
        subtitle:
            '${task.startTime} · ${task.durationMinutes} phút · ${task.subject}',
        done: _completedTasks.contains(key),
      ),
      tag: task.relatedDeadlineId == null ? 'Tự học' : 'Deadline',
      onChanged: () => setState(() {
        if (!_completedTasks.add(key)) _completedTasks.remove(key);
      }),
      onAdd: () => _addTask(day, task, key),
      added: _addedTasks.contains(key),
    );
  }

  Future<void> _addTask(AiStudyDay day, AiStudyTask task, String key) async {
    final timeParts = task.startTime.split(':');
    final hour = int.tryParse(timeParts.first) ?? 19;
    final minute = int.tryParse(timeParts.last) ?? 0;
    final startMinute = hour * 60 + minute;
    final endMinute = (startMinute + task.durationMinutes).clamp(0, 23 * 60 + 59);
    final event = CalendarEvent(
      id: const Uuid().v4(),
      title: task.title,
      subject: task.subject,
      type: CalendarEventType.selfStudy,
      format: CalendarEventFormat.selfStudy,
      date: _dateOnly(day.date),
      startTime: TimeOfDay(hour: hour, minute: minute),
      endTime: TimeOfDay(hour: endMinute ~/ 60, minute: endMinute % 60),
      location: '',
      note: task.reason,
      repeat: 'Không lặp',
      reminder: 'Trước 1 tiếng',
      checklist: const [],
    );

    final success = await ref.read(scheduleControllerProvider.notifier).add(event);
    if (!mounted) return;
    if (success) {
      setState(() => _addedTasks.add(key));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã thêm phiên học vào lịch.')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể thêm phiên học vào lịch.')),
      );
    }
  }

  Future<void> _openQuiz(String quizId) async {
    try {
      await ref.read(loadPublishedQuizBankUseCaseProvider).call();
      if (!mounted) return;
      final quiz = ref.read(quizUseCasesProvider).examById(quizId);
      if (quiz == null) {
        throw StateError('Quiz này chưa có trong bộ câu hỏi đã tải.');
      }
      Navigator.of(context).pushNamed<void>(
        '/ai-quiz-play',
        arguments: AiPlayArgs(examId: quiz.id, timed: false),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể mở quiz: $error')),
      );
    }
  }

  Widget _sourceMessage(AiStudyPlanDelivery delivery) {
    final color = delivery.source == AiStudyPlanSource.fallback
        ? const Color(0xFFFFF2C8)
        : aiCream;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: Color(0xFF9C7600), size: 19),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              delivery.message!,
              style: const TextStyle(fontSize: 11, color: aiNavy, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _adviceCard(AiDeadlineAdvice advice) => Container(
    padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF2C8),
      borderRadius: BorderRadius.circular(17),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.auto_awesome, color: Color(0xFF9C7600), size: 21),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Phân tích deadline gần nhất',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF9C7600),
                ),
              ),
              Text(
                '${advice.title}: ${advice.advice}',
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10,
                  height: 14 / 10,
                  color: aiNavy,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _recommendationTile(
    AiPlanRecommendation recommendation, {
    required IconData icon,
    VoidCallback? onTap,
  }) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(15),
      side: const BorderSide(color: Color(0xFFE7E3D8)),
    ),
    child: ListTile(
      onTap: onTap,
      leading: Icon(icon, color: aiNavy, size: 20),
      title: Text(
        recommendation.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: aiNavy,
        ),
      ),
      subtitle: Text(
        '${recommendation.subject} · ${recommendation.reason}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 10, color: Color(0xFF8A93AA)),
      ),
      trailing: onTap == null
          ? null
          : const Icon(Icons.chevron_right, color: aiNavy, size: 19),
    ),
  );

  Widget _emptyRecommendation(String message) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      message,
      style: const TextStyle(fontSize: 11, color: Color(0xFF8A93AA)),
    ),
  );

  Widget _stateCard({
    required IconData icon,
    required String message,
    required String action,
    required VoidCallback onPressed,
  }) => Padding(
    padding: const EdgeInsets.only(top: 28),
    child: Column(
      children: [
        Icon(icon, size: 36, color: const Color(0xFF8A93AA)),
        const SizedBox(height: 10),
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        TextButton(onPressed: onPressed, child: Text(action)),
      ],
    ),
  );

  String _taskKey(_PlannedTask task) =>
      '${task.day.date.toIso8601String()}-${task.index}-${task.task.title}';

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  bool _sameDate(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;

  String _dateLabel(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}';

  String _dayName(DateTime date) => switch (date.weekday) {
    DateTime.monday => 'T2',
    DateTime.tuesday => 'T3',
    DateTime.wednesday => 'T4',
    DateTime.thursday => 'T5',
    DateTime.friday => 'T6',
    DateTime.saturday => 'T7',
    _ => 'CN',
  };
}

class _PlannedTask {
  const _PlannedTask({
    required this.day,
    required this.task,
    required this.index,
  });

  final AiStudyDay day;
  final AiStudyTask task;
  final int index;
}
