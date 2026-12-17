import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class ScheduleChangeNotificationService {
  ScheduleChangeNotificationService._();

  static final instance = ScheduleChangeNotificationService._();
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> showSyncProblem(String message) async {
    if (kIsWeb) return;
    try {
      await _initialize();
      await _plugin.show(
        id: 913043,
        title: 'V-STUDY · Chưa đồng bộ được email',
        body: message,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'vstudy_schedule_changes',
            'Thay đổi thời khóa biểu',
            channelDescription: 'Thông báo thay đổi lịch học từ email trường',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
    } catch (error) {
      debugPrint('Could not show schedule sync problem notification: $error');
    }
  }

  Future<void> showDetected(List<Map<String, Object?>> changes) async {
    if (kIsWeb || changes.isEmpty) return;
    try {
      await _initialize();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.requestNotificationsPermission();
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      await ios?.requestPermissions(alert: true, badge: true, sound: true);
      final first = changes.first;
      final sender = _senderIdentity(first['sender'] as String? ?? '');
      final extra = changes.length > 1
          ? ' và ${changes.length - 1} thay đổi khác'
          : '';
      final applied = first['auto_applied'] == true;
      await _plugin.show(
        id: 913042,
        title: sender.$1.isEmpty
            ? applied
                  ? 'V-STUDY: Đã tự cập nhật lịch'
                  : 'V-STUDY: ${_changeLabel(first['type'])}'
            : 'V-STUDY · ${sender.$1}',
        body:
            '${_changeSummary(first)}${sender.$2.isEmpty ? '' : ' · ${sender.$2}'}$extra. ${applied ? 'Lịch đã được tự động cập nhật.' : 'Chưa thể tự cập nhật; hãy mở ứng dụng để kiểm tra.'}',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'vstudy_schedule_changes',
            'Thay đổi thời khóa biểu',
            channelDescription: 'Thông báo thay đổi lịch học từ email trường',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
    } catch (error) {
      debugPrint('Could not show schedule change notification: $error');
    }
  }

  Future<void> _initialize() async {
    if (_initialized) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    _initialized = true;
  }

  (String, String) _senderIdentity(String sender) {
    final email =
        RegExp(r'<([^<>\s]+@[^<>\s]+)>').firstMatch(sender)?.group(1) ??
        RegExp(
          r'[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}',
          caseSensitive: false,
        ).firstMatch(sender)?.group(0) ??
        '';
    final displayName = sender
        .replaceAll(RegExp(r'<[^<>]*>'), '')
        .replaceAll(RegExp(r'["\u201c\u201d]'), '')
        .trim();
    final name = displayName.isEmpty || displayName == email
        ? (email.isEmpty ? 'Người gửi' : email)
        : displayName;
    return (name, email);
  }

  String _changeLabel(Object? type) => switch (type) {
    'cancel' => 'Có buổi học được báo nghỉ',
    'makeup' => 'Có lịch học bù mới',
    'room_change' => 'Có thay đổi phòng học',
    'time_change' => 'Có thay đổi giờ học',
    'exam' => 'Có lịch thi mới',
    _ => 'Phát hiện thay đổi lịch học',
  };

  String _changeSummary(Map<String, Object?> change) {
    final type = change['type'];
    final subject = (change['subject'] as String?)?.trim();
    final originalDate = _formatDate(change['original_date']);
    final newDate = _formatDate(change['new_date']);
    final room = (change['room'] as String?)?.trim();
    final subjectText = subject == null || subject.isEmpty
        ? 'Môn học'
        : subject;
    return switch (type) {
      'cancel' =>
        'Nghỉ học: $subjectText${originalDate == null ? '' : ' ngày $originalDate'}',
      'makeup' =>
        'Học bù: $subjectText${newDate == null ? '' : ' ngày $newDate'}',
      'room_change' =>
        'Đổi phòng: $subjectText${room == null || room.isEmpty ? '' : ' sang phòng $room'}',
      'time_change' =>
        'Đổi giờ: $subjectText${newDate == null ? '' : ' ngày $newDate'}',
      'exam' =>
        'Lịch thi: $subjectText${newDate == null ? '' : ' ngày $newDate'}',
      _ => 'Thông báo mới về $subjectText',
    };
  }

  String? _formatDate(Object? value) {
    if (value is! String) return null;
    final date = DateTime.tryParse(value);
    return date == null ? null : '${date.day}/${date.month}';
  }
}
