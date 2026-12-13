import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/datasources/stats_service.dart';
import '../../data/models/stats_models.dart';
import '../../domain/services/foreground_activity_aggregator.dart';

class ActivityDurationDetailScreen extends StatefulWidget {
  const ActivityDurationDetailScreen({super.key, required this.date});

  final DateTime date;

  @override
  State<ActivityDurationDetailScreen> createState() =>
      _ActivityDurationDetailScreenState();
}

class _ActivityDurationDetailScreenState
    extends State<ActivityDurationDetailScreen> {
  bool _retrying = false;
  bool _hasSelectedDate = false;
  _ActivityPeriod _period = _ActivityPeriod.day;
  late DateTime _selectedDate;

  static const _navy = Color(0xFF24345F);

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.date;
    _hasSelectedDate = true;
    StatsService.instance.addListener(_onStatsChanged);
  }

  @override
  void dispose() {
    StatsService.instance.removeListener(_onStatsChanged);
    super.dispose();
  }

  void _onStatsChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _retry() async {
    setState(() => _retrying = true);
    try {
      await StatsService.instance.hydrateFromSupabase(Supabase.instance.client);
    } catch (_) {
      // StatsService retains the visible error for this view.
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = StatsService.instance;
    final start = switch (_period) {
      _ActivityPeriod.day => DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
      ),
      _ActivityPeriod.week => DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day - (_selectedDate.weekday - 1),
      ),
      _ActivityPeriod.month => DateTime(_selectedDate.year, _selectedDate.month),
    };
    final end = switch (_period) {
      _ActivityPeriod.day => start.add(const Duration(days: 1)),
      _ActivityPeriod.week => start.add(const Duration(days: 7)),
      _ActivityPeriod.month => DateTime(start.year, start.month + 1),
    };
    final result = stats.foregroundActivityForRange(start, end);
    final hasError = stats.remoteDataError != null || stats.syncError != null;
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF3E5C8), Color(0xFFD2DCF5)], stops: [0.28, 0.72])),
        child: SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.chevron_left, color: _navy)), const SizedBox(width: 4), const Text('Thời gian hoạt động', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: _navy))]),
          const SizedBox(height: 8),
          SegmentedButton<_ActivityPeriod>(segments: const [ButtonSegment(value: _ActivityPeriod.day, label: Text('Ngày')), ButtonSegment(value: _ActivityPeriod.week, label: Text('Tuần')), ButtonSegment(value: _ActivityPeriod.month, label: Text('Tháng'))], selected: {_period}, onSelectionChanged: (selected) => setState(() => _period = selected.first), style: SegmentedButton.styleFrom(backgroundColor: Colors.white, selectedBackgroundColor: _navy, selectedForegroundColor: Colors.white)),
          const SizedBox(height: 10),
          Card(color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: ListTile(
            title: Text(_hasSelectedDate ? '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}' : 'Chọn ngày để xem hoạt động', style: const TextStyle(color: _navy, fontWeight: FontWeight.w600)),
            trailing: IconButton(tooltip: 'Mở lịch chọn ngày', icon: const Icon(Icons.calendar_month_outlined, color: _navy), onPressed: () async {
              final picked = await showDatePicker(context: context, initialDate: _selectedDate, firstDate: DateTime(2000), lastDate: DateTime(2100), helpText: 'Chọn ngày xem hoạt động');
              if (picked != null && mounted) setState(() { _selectedDate = picked; _hasSelectedDate = true; });
            }),
          )),
          const SizedBox(height: 8),
          Expanded(child: _hasSelectedDate
              ? ActivityDurationBreakdown(result: result, date: _selectedDate, hasError: hasError, isLoading: _retrying, onRetry: _retry)
              : const SizedBox.shrink()),
        ]))),
      ),
    );
  }
}

class ActivityDurationBreakdown extends StatelessWidget {
  const ActivityDurationBreakdown({
    super.key,
    required this.result,
    this.date,
    this.hasError = false,
    this.isLoading = false,
    this.onRetry,
  });

  final ForegroundActivityResult result;
  final DateTime? date;
  final bool hasError;
  final bool isLoading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        Card(
          color: const Color(0xFF334878),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          elevation: 5,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ngày ${date?.day ?? DateTime.now().day}/${date?.month ?? DateTime.now().month}', style: const TextStyle(color: Color(0xFFFFD34F), fontWeight: FontWeight.w700, fontSize: 11)),
                const SizedBox(height: 2),
                Text(formatActivityDuration(result.totalForegroundSeconds), style: const TextStyle(color: Colors.white, fontSize: 27, height: 1.1, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                ClipRRect(borderRadius: BorderRadius.circular(10), child: LinearProgressIndicator(value: result.totalForegroundSeconds <= 0 ? 0 : 1, minHeight: 8, backgroundColor: const Color(0xFFB8A4D8), valueColor: const AlwaysStoppedAnimation(Color(0xFFE7BC32)))),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (isLoading)
          const Center(child: CircularProgressIndicator())
        else if (hasError)
          Card(
            color: Colors.white,
            child: Column(
              children: [
                const Text('Không thể tải dữ liệu hoạt động.'),
                TextButton(onPressed: onRetry, child: const Text('Thử lại')),
              ],
            ),
          )
        else if (result.totalForegroundSeconds <= 0)
          const Center(
            child: Text('Chưa có dữ liệu hoạt động trong khoảng này.'),
          )
        else
          ...result.breakdown
              .where((row) => row.durationSeconds > 0)
              .map((row) => _ActivityDurationRow(row: row)),
      ],
    );
  }
}

enum _ActivityPeriod { day, week, month }

class _ActivityDurationRow extends StatelessWidget {
  const _ActivityDurationRow({required this.row});

  final ActivityDuration row;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
    elevation: 2,
    child: ListTile(
      leading: CircleAvatar(backgroundColor: const Color(0xFFE7EDF9), child: Icon(switch(row.activityType) {'read' => Icons.menu_book_outlined, 'quiz' => Icons.check_box_outlined, 'ai' => Icons.auto_awesome, _ => Icons.more_horiz}, color: const Color(0xFF334878), size: 18)),
      title: Text(switch (row.activityType) {
        'read' => 'Đọc tài liệu',
        'quiz' => 'Làm quiz',
        'ai' => 'Hỏi đáp / tóm tắt với AI',
        _ => 'Hoạt động khác',
      }),
      trailing: Text(formatActivityDuration(row.durationSeconds)),
    ),
  );
}
