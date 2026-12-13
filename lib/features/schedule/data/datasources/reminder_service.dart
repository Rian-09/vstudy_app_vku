import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/entities/schedule_event.dart';

DateTime reminderTimeForEvent(ScheduleEvent event, Duration offset) {
  final anchor = event.type == ScheduleEventType.deadline
      ? event.endsAt
      : event.startsAt;
  return anchor.subtract(offset);
}

class ReminderService {
  ReminderService._();

  static final instance = ReminderService._();
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _disabled = false;

  Future<bool> requestPermissions() async {
    if (kIsWeb) return false;
    await initialize();
    if (_disabled) return false;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      return await ios.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return true;
  }

  Future<void> initialize() async {
    if (kIsWeb || _initialized || _disabled) return;
    tz.initializeTimeZones();
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    try {
      await _plugin.initialize(settings: settings);
      _initialized = true;
    } catch (_) {
      // Test runners and unsupported platforms may not register a plugin
      // implementation. Scheduling remains optional and must not block CRUD.
      _disabled = true;
    }
  }

  Future<void> scheduleFor(ScheduleEvent event) async {
    if (kIsWeb) return;
    await initialize();
    if (_disabled) return;
    await cancelFor(event.id);
    final reminderOffsets = _offsetsFor(event.reminder);
    final reminderAnchor = event.type == ScheduleEventType.deadline
        ? event.endsAt
        : event.startsAt;
    for (final offset in reminderOffsets) {
      final scheduledAt = reminderTimeForEvent(event, offset);
      if (!scheduledAt.isAfter(DateTime.now())) continue;
      await _plugin.zonedSchedule(
        id: _notificationId(event.id, offset),
        title: 'V-STUDY: ${event.title}',
        body: event.type == ScheduleEventType.deadline
            ? 'Sắp đến hạn lúc ${_timeLabel(reminderAnchor)}.'
            : 'Sắp đến giờ học lúc ${_timeLabel(reminderAnchor)}.',
        scheduledDate: tz.TZDateTime.from(scheduledAt, tz.local),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'vstudy_deadlines',
            'Deadline và lịch học',
            channelDescription: 'Nhắc deadline và lịch học V-STUDY',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  Future<void> cancelFor(String eventId) async {
    if (kIsWeb) return;
    await initialize();
    if (_disabled) return;
    await _plugin.cancel(id: _notificationId(eventId, const Duration(days: 1)));
    await _plugin.cancel(
      id: _notificationId(eventId, const Duration(hours: 1)),
    );
  }

  List<Duration> _offsetsFor(String reminder) {
    if (reminder.contains('30 phút')) return const [Duration(minutes: 30)];
    if (reminder.contains('1 ngày') && reminder.contains('1 tiếng')) {
      return const [Duration(days: 1), Duration(hours: 1)];
    }
    if (reminder.contains('1 ngày')) return const [Duration(days: 1)];
    if (reminder.contains('1 tiếng')) return const [Duration(hours: 1)];
    return const [];
  }

  int _notificationId(String eventId, Duration offset) =>
      Object.hash(eventId, offset.inMinutes) & 0x7fffffff;

  String _timeLabel(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
}
