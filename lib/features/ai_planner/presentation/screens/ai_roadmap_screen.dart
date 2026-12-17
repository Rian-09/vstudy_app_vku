import 'package:flutter_application_1/core/widgets/auth_widgets.dart';
import 'package:flutter_application_1/features/ai_planner/data/datasources/ai_remote_datasource.dart';
import 'package:flutter_application_1/features/ai_planner/data/datasources/ai_service.dart';
import 'package:flutter_application_1/features/ai_planner/data/models/ai_models.dart';
import 'package:flutter_application_1/features/ai_planner/presentation/widgets/ai_widgets.dart';
import 'package:flutter_application_1/features/schedule/data/models/calendar_event.dart';
import 'package:flutter_application_1/features/schedule/data/models/schedule_event_mapper.dart';
import 'package:flutter_application_1/features/schedule/data/models/schedule_event_id.dart';
import 'package:flutter_application_1/features/schedule/data/datasources/reminder_service.dart';
import 'package:flutter_application_1/features/schedule/domain/entities/schedule_event.dart';
import 'package:flutter_application_1/features/schedule/presentation/providers/schedule_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AiRoadmapScreen extends ConsumerStatefulWidget {
  const AiRoadmapScreen({super.key, this.initialRoadmapId});
  final String? initialRoadmapId;
  @override
  ConsumerState<AiRoadmapScreen> createState() => _AiRoadmapScreenState();
}

class _AiRoadmapScreenState extends ConsumerState<AiRoadmapScreen> {
  final _goalController = TextEditingController();
  bool _generating = false;
  bool _savingToSchedule = false;
  String? _generationError;
  AiStudyRoadmap? _roadmap;
  DateTime? _examDate;
  TimeOfDay? _examTime;
  List<AiStudyRoadmap> _roadmapHistory = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadRoadmapHistory());
  }

  @override
  void dispose() {
    _goalController.dispose();
    super.dispose();
  }

  Future<void> _generateRoadmap() async {
    final goal = _goalController.text.trim();
    if (_generating) return;
    if (goal.isEmpty) {
      setState(() => _generationError = 'Nhập mục tiêu ôn tập trước khi tạo.');
      return;
    }
    if (_examDate != null && _examTime == null) {
      setState(() => _generationError = 'Vui lòng chọn giờ thi.');
      return;
    }
    setState(() {
      _generating = true;
      _generationError = null;
      _roadmap = null;
    });
    try {
      final roadmap = await AiRemoteDataSource(Supabase.instance.client)
          .generateRoadmap(
            goal,
            examDate: _examDate,
            examTime: _examTime == null ? null : formatCalendarTime(_examTime!),
          );
      if (mounted) setState(() => _roadmap = roadmap);
      await _loadRoadmapHistory();
    } catch (error) {
      if (mounted) setState(() => _generationError = error.toString());
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _chooseExamDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _examDate ?? now.add(const Duration(days: 14)),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 366)),
      helpText: 'Chọn ngày thi',
    );
    if (selected == null || !mounted) return;
    setState(() => _examDate = selected);
  }

  Future<void> _chooseExamTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _examTime ?? const TimeOfDay(hour: 9, minute: 0),
      helpText: 'Chọn giờ bắt đầu thi',
    );
    if (selected == null || !mounted) return;
    setState(() => _examTime = selected);
  }

  Future<void> _saveRoadmapToSchedule(AiStudyRoadmap roadmap) async {
    final sessions = [
      for (final week in roadmap.weeks)
        for (final day in week.days) _calendarEventForRoadmapDay(roadmap, day),
    ];
    final uniqueSessions = sessions
        .where((session) {
          return !(ref.read(scheduleControllerProvider).valueOrNull ?? const [])
              .any(
                (saved) =>
                    saved.note.startsWith('ai-roadmap:${roadmap.id}') &&
                    saved.startsAt == session.startsAt &&
                    saved.endsAt == session.endsAt,
              );
        })
        .toList(growable: false);
    if (uniqueSessions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Các buổi trong lộ trình đã được lưu.')),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Thêm lộ trình vào thời khóa biểu?'),
        content: Text(
          'Thêm ${uniqueSessions.length} buổi tự học vào lịch và nhắc trước giờ bắt đầu một tiếng?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Để sau'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Thêm vào lịch'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _savingToSchedule = true);
    var savedCount = 0;
    try {
      final remindersGranted = await ReminderService.instance
          .requestPermissions();
      final sessionsToSave = remindersGranted
          ? uniqueSessions
          : uniqueSessions
                .map(
                  (session) => session.copyWith(reminder: 'Không nhắc trước'),
                )
                .toList(growable: false);
      for (final session in sessionsToSave) {
        final saved = await ref
            .read(scheduleControllerProvider.notifier)
            .add(session);
        if (!saved) {
          throw StateError('Không thể lưu buổi "${session.title}".');
        }
        savedCount++;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              remindersGranted
                  ? 'Đã thêm $savedCount buổi học vào thời khóa biểu.'
                  : 'Đã thêm $savedCount buổi, nhưng thông báo chưa được cấp quyền.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              savedCount == 0
                  ? 'Không thể lưu lộ trình: $error'
                  : 'Đã lưu $savedCount/${uniqueSessions.length} buổi. Lỗi: $error',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _savingToSchedule = false);
    }
  }

  CalendarEvent _calendarEventForRoadmapDay(
    AiStudyRoadmap roadmap,
    AiRoadmapDay day,
  ) {
    final date = day.day.split('-').map(int.parse).toList(growable: false);
    final start = day.startTime
        .split(':')
        .map(int.parse)
        .toList(growable: false);
    final end = day.endTime.split(':').map(int.parse).toList(growable: false);
    final tasks = day.tasks;
    final title = tasks.first.length > 80
        ? '${tasks.first.substring(0, 77)}...'
        : tasks.first;
    return CalendarEvent(
      id: newScheduleEventId(),
      title: title,
      subject: roadmap.goal,
      type: CalendarEventType.selfStudy,
      format: CalendarEventFormat.selfStudy,
      date: DateTime(date[0], date[1], date[2]),
      startTime: TimeOfDay(hour: start[0], minute: start[1]),
      endTime: TimeOfDay(hour: end[0], minute: end[1]),
      location: '',
      note: 'ai-roadmap:${roadmap.id}\n${roadmap.title}\n${tasks.join('\n')}',
      repeat: 'Không lặp lại',
      reminder: 'Trước 1 tiếng',
      checklist: tasks,
    );
  }

  Future<void> _loadRoadmapHistory() async {
    try {
      final history = await AiRemoteDataSource(Supabase.instance.client)
          .getRoadmapHistory();
      if (mounted) {
        setState(() {
          _roadmapHistory = history;
          final id = widget.initialRoadmapId;
          if (id != null) {
            _roadmap = history.where((item) => item.id == id).firstOrNull;
          }
        });
      }
    } catch (_) {
      // Keep the current roadmap visible when history is temporarily unavailable.
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheduleModels =
        ref.watch(scheduleControllerProvider).valueOrNull ?? const [];
    final now = DateTime.now();
    final scheduleEvents = expandCalendarEventsForRange(
      scheduleModels,
      now,
      now.add(const Duration(days: 7)),
    ).map((event) => event.toEntity()).toList(growable: false);
    final classEvents = AiService.confirmedClassesForRoadmap(
      scheduleEvents,
      from: now,
    );
    final tasks = AiService.roadmapTasksForSchedule(classEvents, from: now);
    final nextClass = classEvents
        .where((event) => event.startsAt.isAfter(now))
        .firstOrNull;
    final weekStart = DateTime(now.year, now.month, now.day - now.weekday + 1);
    final done = tasks.where((task) => task.done).length;
    final readiness = (64 + done * 9).clamp(0, 100);
    return AuthBackground(
      child: SafeArea(
        child: Column(
          children: [
            const AiScreenHeader(
              title: 'Lộ trình ôn tập',
              subtitle: 'AI lập theo lịch thi của bạn',
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 80),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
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
                                  nextClass == null
                                      ? 'Lịch học sắp tới'
                                      : 'Buổi học tiếp theo',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 11,
                                    color: Color(0xFFD8DCE7),
                                  ),
                                ),
                              ),
                              if (nextClass != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 6,
                                  ),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFC9A227),
                                    borderRadius: BorderRadius.all(
                                      Radius.circular(15),
                                    ),
                                  ),
                                  child: Text(
                                    '${nextClass.startsAt.day}/${nextClass.startsAt.month}/${nextClass.startsAt.year}',
                                    style: TextStyle(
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
                            nextClass?.subject ??
                                'Chưa có lịch học đã xác nhận',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          if (nextClass != null)
                            Text(
                              '${_weekdayName(nextClass.startsAt.weekday)} · ${nextClass.startsAt.hour.toString().padLeft(2, '0')}:${nextClass.startsAt.minute.toString().padLeft(2, '0')}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFFD8DCE7),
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
                            'Sẵn sàng $readiness%',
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
                    const SizedBox(height: 24),
                    TextField(
                      controller: _goalController,
                      maxLength: 1000,
                      decoration: const InputDecoration(
                        labelText: 'Mục tiêu ôn tập',
                        hintText: 'Ví dụ: Ôn thi Giải tích trong 2 tuần',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    Card(
                      child: Column(
                        children: [
                          ListTile(
                            title: Text(
                              _examDate == null
                                  ? 'Ngày thi (không bắt buộc)'
                                  : 'Ngày thi: ${_examDate!.day}/${_examDate!.month}/${_examDate!.year}',
                            ),
                            subtitle: Text(
                              _examDate == null
                                  ? 'Chọn ngày thi để chia lộ trình theo thời gian còn lại.'
                                  : 'AI sẽ tránh xếp buổi học sau ngày thi.',
                            ),
                            trailing: TextButton(
                              onPressed: _chooseExamDate,
                              child: Text(
                                _examDate == null ? 'Chọn ngày' : 'Đổi ngày',
                              ),
                            ),
                          ),
                          if (_examDate != null)
                            ListTile(
                              title: Text(
                                _examTime == null
                                    ? 'Giờ thi chưa được chọn'
                                    : 'Giờ thi: ${formatCalendarTime(_examTime!)}',
                              ),
                              subtitle: const Text(
                                'Mỗi buổi ôn phải kết thúc trước giờ thi ít nhất một tiếng.',
                              ),
                              trailing: TextButton(
                                onPressed: _chooseExamTime,
                                child: Text(
                                  _examTime == null ? 'Chọn giờ' : 'Đổi giờ',
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    PrimaryButton(
                      label: _generating
                          ? 'Đang lập lộ trình...'
                          : 'Tạo lộ trình AI',
                      onPressed: _generating ? null : _generateRoadmap,
                      height: 48,
                      borderRadius: 20,
                      showArrow: false,
                    ),
                    if (_generationError != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          _generationError!,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                    if (_roadmap case final roadmap?) ...[
                      const SizedBox(height: 14),
                      Text(
                        roadmap.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(roadmap.overview),
                      if (roadmap.insufficientData)
                        const Text(
                          'Dữ liệu học gần đây còn ít; lộ trình được tạo ở mức cơ bản.',
                        ),
                      for (final week in roadmap.weeks) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Tuần ${week.week}: ${week.focus}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        for (final day in week.days)
                          ListTile(
                            dense: true,
                            title: Text(
                              '${day.day} · ${day.startTime}–${day.endTime}',
                            ),
                            subtitle: Text(day.tasks.join(' · ')),
                            trailing: Text('${day.minutes} phút'),
                          ),
                      ],
                      const SizedBox(height: 10),
                      PrimaryButton(
                        label: _savingToSchedule
                            ? 'Đang thêm vào thời khóa biểu...'
                            : 'Lưu các buổi vào thời khóa biểu',
                        onPressed: _savingToSchedule
                            ? null
                            : () => _saveRoadmapToSchedule(roadmap),
                        height: 48,
                        borderRadius: 20,
                        showArrow: false,
                      ),
                    ],
                    if (_roadmapHistory.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      const Text(
                        'Lộ trình đã lưu',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      for (final saved in _roadmapHistory)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            saved.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            saved.goal,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.history),
                          onTap: () => setState(() {
                            _roadmap = saved;
                            _goalController.text = saved.goal;
                          }),
                        ),
                    ],
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: const Color(0xFFE7E3D8)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (var i = 0; i < 7; i++)
                            _day(i, weekStart.add(Duration(days: i)), now),
                        ],
                      ),
                    ),
                    const SizedBox(height: 17),
                    Text(
                      'Hôm nay · ${now.day}/${now.month}',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: aiNavy,
                      ),
                    ),
                    const SizedBox(height: 11),
                    if (tasks.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'Chưa có lịch học đã xác nhận để lập lộ trình. Hãy thêm lịch trong Thời khóa biểu.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: aiNavy),
                        ),
                      ),
                    for (var i = 0; i < tasks.length; i++) ...[
                      RoadmapTaskTile(
                        task: tasks[i],
                        tag: 'Lịch học',
                        onChanged: () => ref
                            .read(scheduleControllerProvider.notifier)
                            .updateStatus(
                              classEvents[i].id,
                              classEvents[i].status == ScheduleEventStatus.done
                                  ? ScheduleEventStatus.todo
                                  : ScheduleEventStatus.done,
                            ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _day(int index, DateTime date, DateTime now) {
    const labels = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
    final active =
        date.year == now.year && date.month == now.month && date.day == now.day;
    return Column(
      children: [
        Text(
          labels[index],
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
            color: active ? aiNavy : const Color(0xFFD9DDE7),
            borderRadius: BorderRadius.circular(11),
            border: active ? Border.all(color: aiGold, width: 2) : null,
          ),
          child: Text(
            '${date.day}',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: active ? Colors.white : aiNavy,
            ),
          ),
        ),
      ],
    );
  }

  String _weekdayName(int weekday) => switch (weekday) {
    1 => 'Thứ hai',
    2 => 'Thứ ba',
    3 => 'Thứ tư',
    4 => 'Thứ năm',
    5 => 'Thứ sáu',
    6 => 'Thứ bảy',
    _ => 'Chủ nhật',
  };
}
