import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../ai_planner/domain/entities/ocr_schedule_draft.dart';
import '../../domain/entities/schedule_event.dart';
import '../../domain/usecases/schedule_usecases.dart';
import '../providers/schedule_providers.dart';
import '../widgets/timetable_weekly_draft_view.dart';

class TimetableImportReviewScreen extends ConsumerStatefulWidget {
  const TimetableImportReviewScreen({
    super.key,
    required this.draft,
    required this.savedEvents,
    this.diagnostics = const [],
    this.onConfirm,
  });

  final WeeklyScheduleDraft draft;
  final List<ScheduleEvent> savedEvents;
  final List<String> diagnostics;
  final Future<void> Function(WeeklyScheduleDraft draft)? onConfirm;

  @override
  ConsumerState<TimetableImportReviewScreen> createState() =>
      _TimetableImportReviewScreenState();
}

class _TimetableImportReviewScreenState
    extends ConsumerState<TimetableImportReviewScreen> {
  late WeeklyScheduleDraft _draft;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _draft = widget.draft;
  }

  List<ScheduleConflict> get _conflicts =>
      const CompareScheduleDraftUseCase()(_draft, widget.savedEvents);

  void _updateEntry(int index, ScheduleEntryDraft entry) {
    final entries = [..._draft.entries];
    entries[index] = entry;
    setState(() => _draft = _draft.copyWith(entries: entries));
  }

  Future<void> _confirm() async {
    if (_draft.entries.any(
      (entry) =>
          entry.subject.trim().isEmpty || entry.subject == 'Chưa xác định',
    )) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng bổ sung tên môn học chưa nhận diện được.'),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final action = widget.onConfirm;
      if (action != null) {
        await action(_draft);
      } else {
        await ref.read(confirmTimetableScheduleUseCaseProvider)(_draft);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không lưu được thời khóa biểu: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final conflicts = _conflicts;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kiểm tra thời khóa biểu'),
        leading: IconButton(
          tooltip: 'Hủy nhập',
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          icon: const Icon(Icons.close),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Bản nháp tuần · kiểm tra và sửa trước khi lưu',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TimetableWeeklyDraftView(draft: _draft),
                    for (final issue in {
                      ...widget.diagnostics,
                      ..._draft.validationIssues,
                      ...conflicts.map((conflict) => conflict.message),
                      for (final entry in _draft.entries) ...entry.diagnostics,
                    })
                      _WarningTile(message: issue),
                    const SizedBox(height: 12),
                    for (var index = 0; index < _draft.entries.length; index++)
                      _EntryEditor(
                        key: ValueKey('entry-$index'),
                        index: index,
                        entry: _draft.entries[index],
                        onChanged: (entry) => _updateEntry(index, entry),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: const Text('Hủy'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey('confirmTimetableButton'),
                      onPressed: _saving ? null : _confirm,
                      child: _saving
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Xác nhận lưu'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EntryEditor extends StatelessWidget {
  const _EntryEditor({
    super.key,
    required this.index,
    required this.entry,
    required this.onChanged,
  });

  final int index;
  final ScheduleEntryDraft entry;
  final ValueChanged<ScheduleEntryDraft> onChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 7),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Lớp ${index + 1}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextFormField(
              key: ValueKey('subject-$index'),
              decoration: const InputDecoration(labelText: 'Tên môn học'),
              initialValue: entry.subject,
              onChanged: (value) => onChanged(entry.copyWith(subject: value)),
            ),
            TextFormField(
              key: ValueKey('location-$index'),
              decoration: const InputDecoration(
                labelText: 'Phòng học (không bắt buộc)',
              ),
              initialValue: entry.location,
              onChanged: (value) => onChanged(entry.copyWith(location: value)),
            ),
            DropdownButtonFormField<int>(
              key: ValueKey('weekday-$index'),
              initialValue: entry.weekday,
              decoration: const InputDecoration(labelText: 'Ngày trong tuần'),
              items: [
                for (var day = 1; day <= 7; day++)
                  DropdownMenuItem(
                    value: day,
                    child: Text(WeeklyScheduleDraft.weekdays[day - 1]),
                  ),
              ],
              onChanged: (value) {
                if (value != null) onChanged(entry.copyWith(weekday: value));
              },
            ),
            const SizedBox(height: 8),
            const Text('Tiết học'),
            Wrap(
              spacing: 4,
              children: [
                for (var period = 1; period <= 10; period++)
                  FilterChip(
                    label: Text('$period'),
                    selected: entry.periods.contains(period),
                    onSelected: (selected) {
                      final periods = [...entry.periods];
                      if (selected) {
                        periods.add(period);
                      } else {
                        periods.remove(period);
                      }
                      periods.sort();
                      onChanged(entry.copyWith(periods: periods));
                    },
                  ),
              ],
            ),
            DropdownButtonFormField<ClassRepeatChoice>(
              key: ValueKey('repeat-$index'),
              initialValue: entry.repeat,
              decoration: const InputDecoration(labelText: 'Lặp lại'),
              items: const [
                DropdownMenuItem(
                  value: ClassRepeatChoice.none,
                  child: Text('Không lặp lại'),
                ),
                DropdownMenuItem(
                  value: ClassRepeatChoice.weekly,
                  child: Text('Lặp hàng tuần'),
                ),
              ],
              onChanged: (value) {
                if (value != null) onChanged(entry.copyWith(repeat: value));
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _WarningTile extends StatelessWidget {
  const _WarningTile({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF3D1),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        const Icon(Icons.warning_amber_rounded, color: Color(0xFF916B00)),
        const SizedBox(width: 8),
        Expanded(child: Text(message)),
      ],
    ),
  );
}
