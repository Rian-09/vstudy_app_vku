import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:flutter_application_1/features/ai_planner/domain/entities/ocr_deadline_candidate.dart';
import 'package:flutter_application_1/features/ai_planner/domain/repositories/timetable_ocr_repository.dart';
import 'package:flutter_application_1/features/ai_planner/presentation/providers/ai_planner_providers.dart';
import 'package:flutter_application_1/features/ai_planner/presentation/widgets/ai_widgets.dart';
import 'package:flutter_application_1/core/widgets/auth_widgets.dart';
import 'package:flutter_application_1/features/schedule/data/models/calendar_event.dart';
import 'package:flutter_application_1/features/schedule/presentation/providers/schedule_providers.dart';

class ScanScheduleScreen extends ConsumerStatefulWidget {
  const ScanScheduleScreen({super.key});

  @override
  ConsumerState<ScanScheduleScreen> createState() => _ScanScheduleScreenState();
}

class _ScanScheduleScreenState extends ConsumerState<ScanScheduleScreen> {
  final _items = <_EditableDeadline>[];
  bool _isScanning = false;
  bool _isSaving = false;
  String? _error;
  int _savedCount = 0;

  @override
  void dispose() {
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  Future<void> _scan(TimetableImageSource source) async {
    setState(() {
      _isScanning = true;
      _error = null;
    });
    try {
      final found = await ref.read(scanTimetableUseCaseProvider)(source);
      if (!mounted) return;
      if (found == null) return;
      for (final item in _items) {
        item.dispose();
      }
      setState(() {
        _items
          ..clear()
          ..addAll(found.map(_EditableDeadline.new));
        if (found.isEmpty) {
          _error = 'Không tìm thấy ngày học hoặc hạn nộp trong ảnh.';
        }
      });
    } catch (error) {
      if (mounted) setState(() => _error = 'Không thể nhận dạng ảnh: $error');
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _chooseImageSource() async {
    final source = await showModalBottomSheet<TimetableImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Chụp ảnh'),
              onTap: () => Navigator.pop(context, TimetableImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Chọn từ thư viện'),
              onTap: () => Navigator.pop(context, TimetableImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source != null && mounted) await _scan(source);
  }

  Future<void> _selectDate(_EditableDeadline item) async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: item.dueAt.isBefore(now)
          ? DateTime(now.year, now.month, now.day)
          : item.dueAt,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (selected == null || !mounted) return;
    setState(() {
      item.dueAt = DateTime(
        selected.year,
        selected.month,
        selected.day,
        item.dueAt.hour,
        item.dueAt.minute,
      );
    });
  }

  Future<void> _selectTime(_EditableDeadline item) async {
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(item.dueAt),
    );
    if (selected == null || !mounted) return;
    setState(() {
      item.dueAt = DateTime(
        item.dueAt.year,
        item.dueAt.month,
        item.dueAt.day,
        selected.hour,
        selected.minute,
      );
    });
  }

  Future<void> _save() async {
    if (_items.any(
      (item) =>
          item.title.text.trim().isEmpty || item.subject.text.trim().isEmpty,
    )) {
      setState(() => _error = 'Vui lòng nhập tiêu đề và môn học cho mỗi mục.');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });
    final controller = ref.read(scheduleControllerProvider.notifier);
    while (_items.isNotEmpty) {
      final item = _items.first;
      final event = _toCalendarEvent(item);
      final saved = await controller.add(event);
      if (!mounted) return;
      if (!saved) {
        setState(() => _error = 'Không thể lưu "${event.title}" vào lịch.');
        break;
      }
      setState(() {
        _items.removeAt(0).dispose();
        _savedCount++;
      });
    }
    if (mounted) setState(() => _isSaving = false);
  }

  CalendarEvent _toCalendarEvent(_EditableDeadline item) {
    final dueAt = item.dueAt;
    final startsAt = dueAt.subtract(const Duration(minutes: 30));
    final sameDayStart = startsAt.day == dueAt.day
        ? startsAt
        : DateTime(dueAt.year, dueAt.month, dueAt.day);
    return CalendarEvent(
      id: const Uuid().v4(),
      title: item.title.text.trim(),
      subject: item.subject.text.trim(),
      type: CalendarEventType.deadline,
      format: CalendarEventFormat.selfStudy,
      date: DateTime(dueAt.year, dueAt.month, dueAt.day),
      startTime: TimeOfDay.fromDateTime(sameDayStart),
      endTime: TimeOfDay.fromDateTime(dueAt),
      location: '',
      note: 'Được nhận dạng từ ảnh; vui lòng kiểm tra thông tin.',
      repeat: 'Không lặp lại',
      reminder: 'Trước 1 ngày và 1 tiếng',
      checklist: const [],
    );
  }

  String _dateLabel(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/${value.year}';

  String _timeLabel(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => AuthBackground(
    child: SafeArea(
      child: Column(
        children: [
          const AiScreenHeader(
            title: 'Quét lịch học',
            subtitle: 'Nhận dạng ngày và hạn nộp từ ảnh',
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: [
                const Text(
                  'Chụp hoặc chọn ảnh thời khóa biểu, đề cương hay thông báo deadline. '
                  'Nội dung được nhận dạng trên thiết bị và bạn có thể chỉnh sửa trước khi lưu.',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: aiNavy,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _isScanning || _isSaving
                      ? null
                      : _chooseImageSource,
                  icon: _isScanning
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.document_scanner_outlined),
                  label: Text(
                    _isScanning ? 'Đang nhận dạng...' : 'Chụp / chọn ảnh',
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: Colors.red,
                      fontFamily: 'Inter',
                    ),
                  ),
                ],
                if (_savedCount > 0) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Đã thêm $_savedCount mục vào lịch.',
                    style: const TextStyle(
                      color: Color(0xFF287A4B),
                      fontFamily: 'Inter',
                    ),
                  ),
                ],
                if (_items.isEmpty && !_isScanning) ...[
                  const SizedBox(height: 36),
                  const Icon(
                    Icons.event_note_outlined,
                    size: 48,
                    color: Color(0xFF8A93AA),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Các ngày và deadline nhận dạng được sẽ xuất hiện ở đây để bạn kiểm tra.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: Color(0xFF667085),
                    ),
                  ),
                ],
                for (var index = 0; index < _items.length; index++)
                  _buildCandidateCard(_items[index], index),
                if (_items.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _isSaving ? null : _save,
                    child: Text(_isSaving ? 'Đang lưu...' : 'Lưu vào lịch'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildCandidateCard(_EditableDeadline item, int index) => Card(
    margin: const EdgeInsets.only(top: 14),
    color: Colors.white,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Mục ${index + 1}',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    color: aiNavy,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: () {
                  setState(() => _items.remove(item));
                  item.dispose();
                },
                tooltip: 'Xóa mục',
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: item.title,
            decoration: const InputDecoration(labelText: 'Tiêu đề'),
          ),
          TextField(
            controller: item.subject,
            decoration: const InputDecoration(labelText: 'Môn học'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _selectDate(item),
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text(_dateLabel(item.dueAt)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _selectTime(item),
                  icon: const Icon(Icons.access_time),
                  label: Text(_timeLabel(item.dueAt)),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _EditableDeadline {
  _EditableDeadline(OcrDeadlineCandidate candidate)
    : title = TextEditingController(text: candidate.title),
      subject = TextEditingController(text: candidate.subject),
      dueAt = candidate.dueAt;

  final TextEditingController title;
  final TextEditingController subject;
  DateTime dueAt;

  void dispose() {
    title.dispose();
    subject.dispose();
  }
}
