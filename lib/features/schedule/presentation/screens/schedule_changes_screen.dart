import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/schedule_change.dart';
import '../providers/mail_sync_providers.dart';
import '../providers/schedule_providers.dart';

class ScheduleChangesScreen extends ConsumerStatefulWidget {
  const ScheduleChangesScreen({super.key});

  @override
  ConsumerState<ScheduleChangesScreen> createState() =>
      _ScheduleChangesScreenState();
}

class _ScheduleChangesScreenState extends ConsumerState<ScheduleChangesScreen> {
  bool _busy = false;
  bool _connected = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final restored = await ref
            .read(gmailRepositoryProvider)
            .restoreConnection();
        if (mounted && restored) setState(() => _connected = true);
      } catch (_) {
        // Keep the disconnected state if Google cannot restore silently.
      }
    });
  }

  Future<void> _connect() async {
    setState(() => _busy = true);
    try {
      final email = await ref.read(gmailRepositoryProvider).connect();
      if (!mounted) return;
      setState(() => _connected = true);
      _message('Đã kết nối $email. Đang tự động kiểm tra email lịch học.');
      unawaited(_scanAfterConnection());
    } catch (error) {
      if (mounted) _message('Không thể kết nối Google: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _scanAfterConnection() async {
    try {
      await scanScheduleMails(ref);
    } catch (error) {
      if (mounted) _message('Chưa thể tự động quét email: $error');
    }
  }

  Future<void> _scan() async {
    setState(() => _busy = true);
    try {
      final changes = await scanScheduleMails(ref);
      if (!mounted) return;
      final applied = changes
          .where((change) => change['auto_applied'] == true)
          .length;
      final needsReview = changes.length - applied;
      _message(
        changes.isEmpty
            ? 'Không tìm thấy thông báo lịch học mới.'
            : needsReview == 0
            ? 'Đã tự động cập nhật $applied thay đổi lịch.'
            : 'Đã tự cập nhật $applied thay đổi; còn $needsReview thay đổi cần kiểm tra.',
      );
    } catch (error) {
      if (mounted) _message('Không thể quét email: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _syncCalendar() async {
    setState(() => _busy = true);
    try {
      await ref.read(googleCalendarSyncServiceProvider).sync();
      if (mounted) _message('Đã đồng bộ lịch V-STUDY lên Google Calendar.');
    } catch (error) {
      if (mounted) {
        final details = error.toString();
        _message(
          details.contains('insufficient_scope')
              ? 'Google Calendar cần được cấp thêm quyền. Nhấn “Kết nối Google” để xác nhận quyền rồi thử lại.'
              : 'Không thể đồng bộ Google Calendar. Kiểm tra kết nối mạng rồi thử lại.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm(ScheduleChange change) async {
    setState(() => _busy = true);
    try {
      await ref.read(applyScheduleChangeUseCaseProvider)(change);
      await ref
          .read(scheduleChangeRepositoryProvider)
          .setStatus(change.id, ScheduleChangeStatus.confirmed);
      try {
        await syncGoogleCalendarIfConnected(ref);
      } catch (_) {
        // Keep the accepted app change even when Google Calendar is offline.
      }
      if (!mounted) return;
      final userId = ref.read(currentUserProvider)?.id;
      if (userId != null) {
        ref.invalidate(pendingScheduleChangesProvider(userId));
      }
      ref.invalidate(scheduleOccurrenceOverridesProvider);
      ref.invalidate(scheduleControllerProvider);
      _message('Đã cập nhật đúng buổi học trong lịch.');
    } catch (error) {
      if (mounted) _message('Chưa thể áp dụng thay đổi: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject(ScheduleChange change) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(scheduleChangeRepositoryProvider)
          .setStatus(change.id, ScheduleChangeStatus.rejected);
      final userId = ref.read(currentUserProvider)?.id;
      if (userId != null) {
        ref.invalidate(pendingScheduleChangesProvider(userId));
      }
    } catch (error) {
      if (mounted) _message('Không thể bỏ qua thông báo: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String value) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(value)));

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final pending = user == null
        ? null
        : ref.watch(pendingScheduleChangesProvider(user.id));
    return Scaffold(
      appBar: AppBar(title: const Text('Thay đổi lịch học')),
      body: user == null
          ? const Center(
              child: Text('Vui lòng đăng nhập để xem thay đổi lịch.'),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _connect,
                          icon: const Icon(Icons.account_circle_outlined),
                          label: Text(
                            _connected ? 'Cấp quyền Google' : 'Kết nối Google',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy || !_connected ? null : _scan,
                          icon: _busy
                              ? const SizedBox.square(
                                  dimension: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.sync),
                          label: const Text('Quét mail'),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _busy || !_connected ? null : _syncCalendar,
                      icon: const Icon(Icons.calendar_month),
                      label: const Text('Đồng bộ Google Calendar'),
                    ),
                  ),
                ),
                Expanded(
                  child: pending == null
                      ? const SizedBox.shrink()
                      : pending.when(
                          loading: () =>
                              const Center(child: CircularProgressIndicator()),
                          error: (error, _) => Center(
                            child: Text('Không tải được thay đổi lịch: $error'),
                          ),
                          data: (changes) => changes.isEmpty
                              ? const Center(
                                  child: Text(
                                    'Chưa có thay đổi lịch nào đang chờ xác nhận.',
                                  ),
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    0,
                                    16,
                                    24,
                                  ),
                                  itemCount: changes.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 10),
                                  itemBuilder: (context, index) =>
                                      _ScheduleChangeCard(
                                        change: changes[index],
                                        busy: _busy,
                                        onConfirm: () =>
                                            _confirm(changes[index]),
                                        onReject: () => _reject(changes[index]),
                                      ),
                                ),
                        ),
                ),
              ],
            ),
    );
  }
}

class _ScheduleChangeCard extends StatelessWidget {
  const _ScheduleChangeCard({
    required this.change,
    required this.busy,
    required this.onConfirm,
    required this.onReject,
  });

  final ScheduleChange change;
  final bool busy;
  final VoidCallback onConfirm;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 7),
          Text(_details),
          if (change.reason.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text('Lý do: ${change.reason}'),
          ],
          const SizedBox(height: 4),
          Text('Độ tin cậy: ${(change.confidence * 100).round()}%'),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : onReject,
                  child: const Text('Bỏ qua'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: busy ? null : onConfirm,
                  child: const Text('Xác nhận'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  String get _title => switch (change.type) {
    ScheduleChangeType.cancel => 'Thông báo nghỉ · ${change.subject}',
    ScheduleChangeType.makeup => 'Lịch học bù · ${change.subject}',
    ScheduleChangeType.roomChange => 'Đổi phòng · ${change.subject}',
    ScheduleChangeType.timeChange => 'Đổi lịch · ${change.subject}',
    ScheduleChangeType.exam => 'Lịch thi · ${change.subject}',
    ScheduleChangeType.other => 'Thông báo lịch · ${change.subject}',
  };

  String get _details {
    final original = _date(change.originalDate);
    final updated = _date(change.newDate);
    final parts = <String>[];
    if (original != null) parts.add('Buổi gốc: $original');
    if (updated != null) parts.add('Ngày mới: $updated');
    if (change.slot.isNotEmpty) parts.add('Giờ: ${change.slot}');
    if (change.room.isNotEmpty) parts.add('Phòng: ${change.room}');
    return parts.isEmpty
        ? 'Email chưa nêu ngày/giờ cụ thể.'
        : parts.join(' · ');
  }

  String? _date(DateTime? value) => value == null
      ? null
      : '${value.day.toString().padLeft(2, '0')}/'
            '${value.month.toString().padLeft(2, '0')}/${value.year}';
}
