import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:flutter_application_1/features/progress/data/datasources/stats_service.dart'
    as data;
import 'package:flutter_application_1/features/progress/data/models/stats_models.dart';
import 'package:flutter_application_1/features/progress/domain/usecases/stats_usecases.dart';
import 'package:flutter_application_1/core/theme/auth_theme.dart';
import 'package:flutter_application_1/core/widgets/auth_widgets.dart';
import 'package:flutter_application_1/features/progress/presentation/widgets/stats_widgets.dart';

import '../../domain/services/foreground_activity_aggregator.dart';

class StudyStatsScreen extends StatefulWidget {
  const StudyStatsScreen({super.key});

  @override
  State<StudyStatsScreen> createState() => _StudyStatsScreenState();
}

class _StudyStatsScreenState extends State<StudyStatsScreen> {
  StatsPeriod _period = StatsPeriod.week;
  final DateTime _selectedWeekDate = DateTime.now();
  final DateTime _selectedMonthDate = DateTime.now();

  StatsService get _stats => StatsService.instance;

  @override
  void initState() {
    super.initState();
    data.StatsService.instance.addListener(_onStatsChanged);
  }

  @override
  void dispose() {
    data.StatsService.instance.removeListener(_onStatsChanged);
    super.dispose();
  }

  void _onStatsChanged() {
    if (mounted) setState(() {});
  }

  void _openDay(DateTime date) {
    Navigator.of(context).pushNamed<void>('/day-detail', arguments: date);
  }

  String get _subtitle => switch (_period) {
    StatsPeriod.week =>
      'Tuần này · ${_formatDate(StatsService.weekStart)} đến '
          '${_formatDate(StatsService.weekStart.add(const Duration(days: 6)))}',
    StatsPeriod.month =>
      'Tháng ${StatsService.month.month}, ${StatsService.month.year}',
    StatsPeriod.semester => 'Học kỳ 1 · 2026–2027',
  };

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}';

  String _formatHours(int minutes) {
    final hours = minutes ~/ 60;
    final remaining = minutes % 60;
    return remaining == 0 ? '${hours}h' : '${hours}h ${remaining}p';
  }

  String get _mostStudiedDay {
    final days = _stats.monthDays.where((day) => day.minutes > 0).toList();
    if (days.isEmpty) return 'Chưa có dữ liệu';
    final best = days.reduce((a, b) => a.minutes >= b.minutes ? a : b);
    return '${_formatDate(best.date)} · ${_formatHours(best.minutes)}';
  }

  @override
  Widget build(BuildContext context) {
    return AuthBackground(
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 80),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StatsPageHeader(
                title: 'Thống kê học tập',
                subtitle: _subtitle,
                onBack: () => Navigator.of(context).maybePop(),
              ),
              if (_stats.hasPendingSync) ...[
                const SizedBox(height: 8),
                const Text(
                  'Một số dữ liệu học tập đang chờ đồng bộ.',
                  textAlign: TextAlign.center,
                  style: AuthTextStyles.caption,
                ),
              ],
              if (_stats.remoteDataError != null ||
                  _stats.goalLoadError != null ||
                  _stats.syncError != null) ...[
                const SizedBox(height: 8),
                const Text(
                  'Không thể tải hoặc đồng bộ dữ liệu học tập. Kiểm tra kết nối rồi thử lại.',
                  textAlign: TextAlign.center,
                  style: AuthTextStyles.caption,
                ),
              ],
              const SizedBox(height: 16),
              PeriodTabs(
                selected: _period,
                onChanged: (period) => setState(() => _period = period),
              ),
              const SizedBox(height: 12),
              _ForegroundActivitySummary(
                onTap: () => Navigator.of(context).pushNamed<void>(
                  '/activity-duration',
                  arguments: DateTime.now(),
                ),
              ),
              const SizedBox(height: 16),
              switch (_period) {
                StatsPeriod.week => _buildWeek(),
                StatsPeriod.month => _buildMonth(),
                StatsPeriod.semester => _buildSemester(),
              },
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWeek() {
    final days = _stats.activityWeekDays;
    final activityTotal = days.fold(0, (total, day) => total + day.minutes);
    final weeklyGoalMinutes = StatsService.weeklyGoalMinutes;
    final goalProgress = weeklyGoalMinutes == 0
        ? 0.0
        : (_stats.weekTotalMinutes / weeklyGoalMinutes).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SummaryCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      formatStudyTime(activityTotal),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 28,
                        height: 36 / 28,
                        fontWeight: FontWeight.w700,
                        color: AuthColors.navy,
                      ),
                    ),
                  ),
                  _StatPill(
                    label: 'Quá hạn ${StatsService.overdueDeadlineCount}',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Thời gian hoạt động theo ngày',
                style: AuthTextStyles.caption,
              ),
              const SizedBox(height: 8),
              StatBarChart(
                days: days,
                selectedDate: _selectedWeekDate,
                onDayTap: _openDay,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: 'Chuỗi ngày học',
                value: '${StatsService.streakDays} ngày',
                detail:
                    'Mục tiêu: đạt ${StatsService.goalDaysMetThisWeek}/7 ngày',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetricCard(
                label: 'Quiz trung bình',
                value: '${StatsService.averageQuizScore}%',
                detail:
                    'Đã ghi nhận ${StatsService.focusSessionCount} phiên học',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SummaryCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      weeklyGoalMinutes == 0
                          ? 'Chưa đặt mục tiêu tuần này'
                          : 'Mục tiêu ${_formatHours(weeklyGoalMinutes)}',
                      style: AuthTextStyles.label,
                    ),
                  ),
                  Text(
                    '${(goalProgress * 100).round()}%',
                    style: AuthTextStyles.caption,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: goalProgress,
                  minHeight: 7,
                  backgroundColor: const Color(0xFFE7E3D8),
                  color: AuthColors.navy,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                weeklyGoalMinutes == 0
                    ? 'Tổng thời gian học ${_formatHours(_stats.weekTotalMinutes)}'
                    : 'Còn ${(weeklyGoalMinutes - _stats.weekTotalMinutes).clamp(0, 1 << 30)}p · Tập trung tổng ${_formatHours(_stats.weekTotalMinutes)}',
                style: AuthTextStyles.caption,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMonth() {
    final activityDays = _stats.activityMonthDays;
    final daysStudied = activityDays.where((day) => day.minutes > 0).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SummaryCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      formatStudyTime(
                        activityDays.fold(
                          0,
                          (total, day) => total + day.minutes,
                        ),
                      ),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 28,
                        height: 36 / 28,
                        fontWeight: FontWeight.w700,
                        color: AuthColors.navy,
                      ),
                    ),
                  ),
                  _StatPill(
                    label:
                        'Hoạt động $daysStudied trên ${activityDays.length} ngày',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              HeatMapGrid(
                month: StatsService.month,
                days: activityDays,
                selectedDate: _selectedMonthDate,
                onDayTap: _openDay,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: 'Chuỗi ngày học',
                value: '${StatsService.streakDays} ngày',
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: _MetricCard(
                label: 'Ngày học nhiều nhất',
                value: _mostStudiedDay,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSemester() {
    final totalHours = StatsService.semesterTotalHours;
    final weeklyHours = StatsService.semesterWeeklyHours;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SummaryCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      totalHours == 0 ? 'Chưa có dữ liệu' : '${totalHours}h',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 28,
                        height: 36 / 28,
                        fontWeight: FontWeight.w700,
                        color: AuthColors.navy,
                      ),
                    ),
                  ),
                  const Text('Học kỳ hiện tại', style: AuthTextStyles.caption),
                ],
              ),
              const SizedBox(height: 12),
              const SizedBox(height: 10),
              const SizedBox(height: 14),
              if (weeklyHours.any((hours) => hours > 0))
                StatLineChart(values: weeklyHours)
              else
                const Center(child: Text('Chưa có dữ liệu theo tuần.')),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text('Mốc nổi bật', style: AuthTextStyles.label),
        const SizedBox(height: 10),
        if (StatsService.semesterInsights.isEmpty)
          const Text('Chưa đủ dữ liệu để tạo nhận xét học kỳ.')
        else
          for (final insight in StatsService.semesterInsights)
            InsightCard(
              title: insight.title,
              detail: insight.detail,
              leading: _InsightBadge(
                child: SvgPicture.asset(
                  'assets/images/stats/stats_trending_up.svg',
                  width: 23,
                  height: 23,
                ),
              ),
            ),
      ],
    );
  }
}

class _ForegroundActivitySummary extends StatelessWidget {
  const _ForegroundActivitySummary({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final total = data.StatsService.instance
        .foregroundActivityForDate(DateTime.now())
        .totalForegroundSeconds;
    return Card(
      color: Colors.white,
      child: ListTile(
        onTap: onTap,
        leading: const Icon(Icons.timer_outlined, color: AuthColors.navy),
        title: const Text('Tổng thời gian hoạt động hôm nay'),
        subtitle: Text(
          total == 0 ? 'Chưa có dữ liệu' : formatActivityDuration(total),
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: statsSuccessTint,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          height: 18 / 12,
          color: Color(0xFF1E6B45),
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.label, required this.value, this.detail});

  final String label;
  final String value;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return SummaryCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              height: 18 / 12,
              color: AuthColors.muted,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 18,
              height: 26 / 18,
              fontWeight: FontWeight.w600,
              color: AuthColors.navy,
            ),
          ),
          if (detail != null) ...[
            const SizedBox(height: 2),
            Text(
              detail!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                height: 18 / 12,
                color: AuthColors.muted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InsightBadge extends StatelessWidget {
  const _InsightBadge({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 39,
      height: 39,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFF6EBC4),
        borderRadius: BorderRadius.circular(10),
      ),
      child: child,
    );
  }
}
