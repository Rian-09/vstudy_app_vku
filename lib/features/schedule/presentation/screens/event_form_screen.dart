import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_application_1/core/theme/auth_theme.dart';
import 'package:flutter_application_1/core/widgets/auth_widgets.dart';
import 'package:flutter_application_1/core/widgets/profile_dialogs.dart';
import 'package:flutter_application_1/features/schedule/data/datasources/deadline_speech_service.dart';
import 'package:flutter_application_1/features/schedule/data/datasources/reminder_service.dart';
import 'package:flutter_application_1/features/schedule/data/models/calendar_event.dart';
import 'package:flutter_application_1/features/schedule/data/models/schedule_event_id.dart';
import 'package:flutter_application_1/features/schedule/domain/services/deadline_voice_parser.dart';
import 'package:flutter_application_1/features/schedule/presentation/providers/schedule_providers.dart';
import 'package:flutter_application_1/features/schedule/presentation/widgets/calendar_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

const _formNavy = Color(0xFF1F2A44);

class EventFormScreen extends ConsumerStatefulWidget {
  const EventFormScreen({super.key, this.event, this.createFromDraft = false});

  final CalendarEvent? event;
  final bool createFromDraft;

  @override
  ConsumerState<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends ConsumerState<EventFormScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _subjectController;
  late final TextEditingController _locationController;
  late final TextEditingController _noteController;
  late final TextEditingController _dateController;
  late DateTime _date;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late CalendarEventType _type;
  late CalendarEventFormat _format;
  late String _repeat;
  late String _reminder;
  bool _isDirty = false;
  bool _submitting = false;
  bool _isListening = false;
  bool _voiceFinalResultReceived = false;
  bool _voiceRecognitionErrorReceived = false;
  String? _voiceMessage;
  String? _voiceError;

  bool get _isEditing => widget.event != null && !widget.createFromDraft;

  bool get _isValid {
    final titleValid = _titleController.text.trim().isNotEmpty;
    final subjectValid =
        _type != CalendarEventType.classSession ||
        _subjectController.text.trim().isNotEmpty;
    final startMinutes = _startTime.hour * 60 + _startTime.minute;
    final endMinutes = _endTime.hour * 60 + _endTime.minute;
    return titleValid && subjectValid && endMinutes > startMinutes;
  }

  @override
  void initState() {
    super.initState();
    final event = widget.event;
    _titleController = TextEditingController(text: event?.title ?? '');
    _subjectController = TextEditingController(text: event?.subject ?? '');
    _locationController = TextEditingController(text: event?.location ?? '');
    _noteController = TextEditingController(text: event?.note ?? '');
    final today = DateTime.now();
    _date = event?.date ?? DateTime(today.year, today.month, today.day);
    _dateController = TextEditingController(text: _dateLabel);
    _startTime = event?.startTime ?? const TimeOfDay(hour: 12, minute: 0);
    _endTime = event?.endTime ?? const TimeOfDay(hour: 20, minute: 0);
    _type = event?.type ?? CalendarEventType.classSession;
    _format = event?.format ?? CalendarEventFormat.inClass;
    _repeat = event?.repeat ?? 'Hằng tuần';
    _reminder = event?.reminder ?? 'Trước 1 tiếng';
    for (final controller in [
      _titleController,
      _subjectController,
      _locationController,
      _noteController,
    ]) {
      controller.addListener(_markDirty);
    }
  }

  void _markDirty() {
    if (!mounted) return;
    setState(() => _isDirty = true);
  }

  void _setType(CalendarEventType type) {
    setState(() {
      _type = type;
      if (type == CalendarEventType.selfStudy) {
        _format = CalendarEventFormat.selfStudy;
      } else if (type == CalendarEventType.free) {
        _format = CalendarEventFormat.free;
      } else if (type == CalendarEventType.deadline) {
        _repeat = 'Không lặp lại';
      } else if (_format == CalendarEventFormat.free) {
        _format = CalendarEventFormat.inClass;
      }
      _isDirty = true;
    });
  }

  Future<void> _toggleVoiceDeadline() async {
    final speech = DeadlineSpeechService.instance;
    if (_isListening || speech.isListening) {
      await speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }

    setState(() {
      _isListening = true;
      _voiceFinalResultReceived = false;
      _voiceRecognitionErrorReceived = false;
      _voiceError = null;
      _voiceMessage = 'Đang nghe... Hãy nói tên deadline và ngày cần nhắc.';
    });
    try {
      final available = await speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          if (status == 'listening') {
            setState(() => _isListening = true);
            return;
          }
          if (status != 'done' && status != 'notListening') return;
          setState(() {
            _isListening = false;
            if (!_voiceFinalResultReceived && !_voiceRecognitionErrorReceived) {
              _voiceMessage = 'Chưa nghe rõ. Hãy thử nói lại.';
            }
          });
        },
        onError: (message) {
          if (!mounted) return;
          final normalizedMessage = message.toLowerCase();
          final noSpeechRecognized =
              normalizedMessage.contains('error_speech_timeout') ||
              normalizedMessage.contains('error_no_match');
          setState(() {
            _isListening = false;
            _voiceRecognitionErrorReceived = true;
            if (noSpeechRecognized) {
              _voiceError = null;
              _voiceMessage = 'Chưa nghe thấy tiếng nói. Hãy kiểm tra microphone, nhấn mic rồi nói ngay.';
            } else {
              _voiceError =
                  'Không thể nhận dạng giọng nói. Kiểm tra quyền microphone hoặc dịch vụ nhận dạng. ($message)';
            }
          });
        },
      );
      if (!mounted) return;
      if (!available) {
        setState(() {
          _isListening = false;
          _voiceError = 'Không có dịch vụ nhận dạng giọng nói. Hãy kiểm tra quyền microphone và dịch vụ giọng nói trên thiết bị.';
        });
        return;
      }

      final locales = await speech.locales();
      final vietnameseLocale = locales
          .where(
            (locale) => locale.localeId
                .toLowerCase()
                .replaceAll('-', '_')
                .startsWith('vi'),
          )
          .firstOrNull;
      if (vietnameseLocale == null) {
        setState(() {
          _isListening = false;
          _voiceError = 'Thiết bị chưa có ngôn ngữ nhận dạng tiếng Việt. Hãy cài ngôn ngữ tiếng Việt trong dịch vụ giọng nói.';
        });
        return;
      }

      await speech.listen(
        localeId: vietnameseLocale.localeId,
        onResult: (result) {
          if (!mounted) return;
          if (result.finalResult && result.recognizedWords.trim().isNotEmpty) {
            _voiceFinalResultReceived = true;
            _applyVoiceTranscript(result.recognizedWords);
          } else if (result.recognizedWords.trim().isNotEmpty) {
            setState(() {
              _voiceMessage = 'Đang nghe: ${result.recognizedWords}';
            });
          }
        },
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _isListening = false;
        _voiceError = 'Không thể bắt đầu nhận dạng giọng nói: $error';
      });
    }
  }

  void _applyVoiceTranscript(String transcript) {
    try {
      final command = const DeadlineVoiceParser().parse(transcript);
      _titleController.text = command.title;
      setState(() {
        _isListening = false;
        _voiceError = null;
        final recognized = <String>['Đã điền: ${command.title}'];
        if (command.dueDate != null) {
          _date = command.dueDate!;
          _dateController.text = _dateLabel;
          recognized.add('ngày ${_formatDate(command.dueDate!)}');
        } else {
          recognized.add('chưa nhận ra ngày');
        }
        if (command.startTime != null) {
          _startTime = command.startTime!;
          final endMinute = _startTime.hour * 60 + _startTime.minute + 60;
          final safeEndMinute = endMinute.clamp(0, 23 * 60 + 59);
          _endTime = TimeOfDay(
            hour: safeEndMinute ~/ 60,
            minute: safeEndMinute % 60,
          );
          recognized.add('lúc ${_startTime.format(context)}');
        } else {
          recognized.add('chưa nhận ra giờ');
        }
        if (command.reminder != null) {
          _reminder = command.reminder!;
          recognized.add(
            command.reminder == 'Không nhắc trước'
                ? 'không nhắc trước'
                : 'nhắc ${command.reminder!.replaceFirst('Trước ', 'trước ')}',
          );
        }
        _voiceMessage =
            '${recognized.join(' · ')}. Vui lòng kiểm tra rồi xác nhận.';
        _isDirty = true;
      });
    } on FormatException catch (error) {
      setState(() {
        _isListening = false;
        _voiceError = error.message;
      });
    }
  }

  Future<void> _selectDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
            primary: _formNavy,
            onPrimary: Colors.white,
            surface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _date = selected;
      _dateController.text = _dateLabel;
      _isDirty = true;
    });
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => ConfirmDialog(
            title: title,
            message: message,
            cancelLabel: 'Hủy',
            confirmLabel: confirmLabel,
            confirmColor: _formNavy,
            onCancel: () => Navigator.of(dialogContext).pop(false),
            onConfirm: () => Navigator.of(dialogContext).pop(true),
          ),
        ) ??
        false;
  }

  Future<void> _save() async {
    if (!_isValid || _submitting) return;
    setState(() => _submitting = true);
    final confirmed = await _confirm(
      title: _isEditing ? 'Xác nhận lưu thay đổi?' : 'Xác nhận thêm lịch?',
      message: _isEditing
          ? 'Bạn có muốn lưu những thay đổi này không?'
          : 'Bạn có muốn thêm lịch trình này không?',
      confirmLabel: _isEditing ? 'Đồng ý' : 'Thêm',
    );
    if (!confirmed || !mounted) {
      if (mounted) setState(() => _submitting = false);
      return;
    }

    final savedEvent = CalendarEvent(
      id: widget.event?.id ?? newScheduleEventId(),
      title: _titleController.text.trim(),
      subject: _subjectController.text.trim(),
      type: _type,
      format: _format,
      date: _date,
      startTime: _startTime,
      endTime: _endTime,
      location: _locationController.text.trim(),
      note: _noteController.text.trim(),
      repeat: _repeat,
      reminder: _reminder,
      checklist: widget.event?.checklist ?? const [],
    );
    final reminderService = ReminderService.instance;
    var notificationsAllowed = await reminderService.notificationConsent;
    if (notificationsAllowed == null && _reminder != 'Không nhắc trước') {
      final enableNotifications = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Bật thông báo lịch?'),
          content: const Text(
            'V-STUDY cần quyền thông báo và quyền báo thức chính xác để nhắc sát thời gian bạn chọn. Android có thể mở Cài đặt để bạn cấp quyền báo thức. Bạn có muốn bật không?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Để sau'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Bật thông báo'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (enableNotifications == true) {
        notificationsAllowed = await reminderService.requestPermissions();
      } else {
        await reminderService.setNotificationConsent(false);
        notificationsAllowed = false;
      }
    } else if (notificationsAllowed == null) {
      // No reminder is requested, so defer the first-time question.
      notificationsAllowed = true;
    }
    if (notificationsAllowed == true && _reminder != 'Không nhắc trước') {
      await reminderService.ensureExactAlarmPermission();
    }
    final success = _isEditing
        ? await ref.read(scheduleControllerProvider.notifier).update(savedEvent)
        : await ref.read(scheduleControllerProvider.notifier).add(savedEvent);
    if (!success || !mounted) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Không thể lưu lịch.')));
      }
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => SuccessPopup(
        message: _reminder != 'Không nhắc trước' && notificationsAllowed == true
            ? _isEditing
                  ? 'Cập nhật thành công! Nhắc lịch đã được bật.'
                  : 'Thêm lịch thành công! Nhắc lịch đã được bật.'
            : _reminder == 'Không nhắc trước'
            ? _isEditing
                  ? 'Đã cập nhật lịch, không bật nhắc trước.'
                  : 'Đã thêm lịch, không bật nhắc trước.'
            : _isEditing
            ? 'Đã cập nhật lịch. Hãy bật quyền thông báo để nhận nhắc lịch.'
            : 'Đã thêm lịch. Hãy bật quyền thông báo để nhận nhắc lịch.',
        autoCloseDuration: const Duration(milliseconds: 1500),
      ),
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _attemptClose() async {
    if (!_isDirty) {
      Navigator.of(context).pop();
      return;
    }
    final shouldDiscard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => ConfirmDialog(
        title: 'Hủy thay đổi?',
        message: 'Các thay đổi chưa lưu sẽ bị hủy.',
        cancelLabel: 'Tiếp tục',
        confirmLabel: 'Hủy thay đổi',
        confirmColor: _formNavy,
        onCancel: () => Navigator.of(dialogContext).pop(false),
        onConfirm: () => Navigator.of(dialogContext).pop(true),
      ),
    );
    if (shouldDiscard == true && mounted) Navigator.of(context).pop();
  }

  String get _dateLabel =>
      '${_date.day.toString().padLeft(2, '0')}/'
      '${_date.month.toString().padLeft(2, '0')}/${_date.year}';

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';

  @override
  void dispose() {
    if (DeadlineSpeechService.instance.isListening) {
      unawaited(DeadlineSpeechService.instance.stop());
    }
    for (final controller in [
      _titleController,
      _subjectController,
      _locationController,
      _noteController,
      _dateController,
    ]) {
      controller
        ..removeListener(_markDirty)
        ..dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isDirty,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _attemptClose();
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: AuthBackground(
          child: SafeArea(
            child: Column(
              children: [
                _FormHeader(
                  title: _isEditing
                      ? 'Chỉnh sửa môn học'
                      : 'Thêm lịch trình mới',
                  onClose: _attemptClose,
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(26, 13, 26, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _FieldLabel('Tên buổi học/ Deadline'),
                        AppTextField(
                          controller: _titleController,
                          label: '',
                          hint: _type == CalendarEventType.deadline
                              ? 'Nhập hoặc nói tên deadline'
                              : 'Nhập tên môn học hoặc deadline',
                          fieldHeight: 43,
                          labelGap: 0,
                          fieldStyle: _CalendarFieldStyles.value,
                          onChanged: (_) => setState(() {}),
                        ),
                        if (_voiceMessage != null || _voiceError != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6, left: 3),
                            child: Text(
                              _voiceError ?? _voiceMessage!,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 11,
                                color: _voiceError == null
                                    ? _formNavy
                                    : Colors.red,
                              ),
                            ),
                          ),
                        if (_type == CalendarEventType.classSession) ...[
                          const SizedBox(height: 12),
                          _FieldLabel('Môn học'),
                          AppTextField(
                            controller: _subjectController,
                            label: '',
                            hint: 'Nhập tên môn học',
                            fieldHeight: 43,
                            labelGap: 0,
                            fieldStyle: _CalendarFieldStyles.value,
                            onChanged: (_) => setState(() {}),
                          ),
                        ],
                        const SizedBox(height: 17),
                        const _FieldLabel('Phân loại'),
                        EventTypeChips(selected: _type, onSelected: _setType),
                        const SizedBox(height: 16),
                        const _FieldLabel('Hình thức'),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            _FormatChip(
                              label: 'Trên lớp',
                              selected: _format == CalendarEventFormat.inClass,
                              onTap: () => setState(() {
                                _format = CalendarEventFormat.inClass;
                                _isDirty = true;
                              }),
                            ),
                            _FormatChip(
                              label: 'Tự học',
                              selected:
                                  _format == CalendarEventFormat.selfStudy,
                              onTap: () => setState(() {
                                _format = CalendarEventFormat.selfStudy;
                                if (_type == CalendarEventType.classSession) {
                                  _type = CalendarEventType.selfStudy;
                                }
                                _isDirty = true;
                              }),
                            ),
                          ],
                        ),
                        const SizedBox(height: 17),
                        const _FieldLabel('Ngày'),
                        AppTextField(
                          controller: _dateController,
                          label: '',
                          hint: 'Chọn ngày mà bạn sẽ thêm vào lịch',
                          readOnly: true,
                          onTap: _selectDate,
                          fieldHeight: 43,
                          labelGap: 0,
                          fieldStyle: _CalendarFieldStyles.value,
                          trailing: Padding(
                            padding: const EdgeInsets.all(9),
                            child: SvgPicture.asset(
                              'assets/images/calendar/date_picker.svg',
                              width: 23,
                              height: 23,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        const _FieldLabel('Thời gian'),
                        TimeRangePicker(
                          start: _startTime,
                          end: _endTime,
                          onStartChanged: (time) => setState(() {
                            _startTime = time;
                            _isDirty = true;
                          }),
                          onEndChanged: (time) => setState(() {
                            _endTime = time;
                            _isDirty = true;
                          }),
                        ),
                        const SizedBox(height: 18),
                        const _FieldLabel('Địa điểm'),
                        AppTextField(
                          controller: _locationController,
                          label: '',
                          hint: 'Ví dụ: Phòng K.P206',
                          fieldHeight: 43,
                          labelGap: 0,
                          fieldStyle: _CalendarFieldStyles.value,
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 18),
                        const _FieldLabel('Thêm ghi chú'),
                        AppTextField(
                          controller: _noteController,
                          label: '',
                          hint: 'Thêm chú thích mà cần lưu ý',
                          fieldHeight: 43,
                          labelGap: 0,
                          fieldStyle: _CalendarFieldStyles.value,
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 22),
                        _RepeatReminderPanel(
                          repeat: _repeat,
                          reminder: _reminder,
                          onRepeatChanged: (value) => setState(() {
                            _repeat = value;
                            _isDirty = true;
                          }),
                          onReminderChanged: (value) => setState(() {
                            _reminder = value;
                            _isDirty = true;
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Bấm nút để xác nhận ${_isEditing ? 'cập nhật' : 'thêm'} lịch trình',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 9,
                            color: _formNavy,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 102,
                        child: PrimaryButton(
                          label: 'Hủy',
                          height: 37,
                          borderRadius: 15,
                          showArrow: false,
                          enabledBackgroundColor: const Color(0xFFD9D9D9),
                          enabledForegroundColor: _formNavy,
                          textStyle: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                          onPressed: _attemptClose,
                        ),
                      ),
                      const SizedBox(width: 14),
                      SizedBox(
                        width: 115,
                        child: PrimaryButton(
                          label: 'Xác nhận',
                          height: 37,
                          borderRadius: 15,
                          showArrow: false,
                          enabledBackgroundColor: _formNavy,
                          disabledBackgroundColor: const Color(0xFFB8BBC4),
                          enabledForegroundColor: Colors.white,
                          disabledForegroundColor: Colors.white,
                          textStyle: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                          onPressed: _isValid && !_submitting ? _save : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FormHeader extends StatelessWidget {
  const _FormHeader({required this.title, required this.onClose});

  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 53,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              onPressed: onClose,
              tooltip: 'Đóng',
              icon: SvgPicture.asset(
                'assets/images/calendar/close.svg',
                width: 20,
                height: 20,
              ),
            ),
          ),
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _formNavy,
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 8),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 11,
          color: _formNavy,
        ),
      ),
    );
  }
}

class _FormatChip extends StatelessWidget {
  const _FormatChip({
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
      color: selected ? _formNavy : const Color(0xFFD9D9D9),
      borderRadius: BorderRadius.circular(15),
      elevation: selected ? 0 : 3,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: SizedBox(
          width: 115,
          height: 37,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : _formNavy,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RepeatReminderPanel extends StatelessWidget {
  const _RepeatReminderPanel({
    required this.repeat,
    required this.reminder,
    required this.onRepeatChanged,
    required this.onReminderChanged,
  });

  final String repeat;
  final String reminder;
  final ValueChanged<String> onRepeatChanged;
  final ValueChanged<String> onReminderChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFD9D9D9),
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            offset: Offset(0, 4),
            blurRadius: 4,
          ),
        ],
      ),
      child: Column(
        children: [
          _DropdownRow(
            label: 'Lặp lại',
            value: repeat,
            options: const ['Không lặp lại', 'Hằng tuần', 'Hằng tháng'],
            onChanged: onRepeatChanged,
          ),
          const Divider(height: 1, color: Color(0xFFB7B7B7)),
          _DropdownRow(
            label: 'Nhắc trước',
            value: reminder,
            options: {
              'Không nhắc trước',
              'Trước 10 phút',
              'Trước 30 phút',
              'Trước 1 tiếng',
              'Trước 1 ngày',
              reminder,
            }.toList(),
            onChanged: onReminderChanged,
          ),
        ],
      ),
    );
  }
}

class _DropdownRow extends StatelessWidget {
  const _DropdownRow({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  color: _formNavy,
                ),
              ),
            ),
            DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: value,
                isDense: true,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  color: _formNavy,
                ),
                items: [
                  for (final option in options)
                    DropdownMenuItem(value: option, child: Text(option)),
                ],
                onChanged: (value) {
                  if (value != null) onChanged(value);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

abstract final class _CalendarFieldStyles {
  static const value = TextStyle(
    fontFamily: 'Inter',
    fontSize: 11,
    height: 14 / 11,
    color: AuthColors.navy,
  );
}
