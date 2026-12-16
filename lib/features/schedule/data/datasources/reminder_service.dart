import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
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

  static const _notificationConsentKey = 'schedule_notification_consent';

  Future<bool?> get notificationConsent async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_notificationConsentKey);
  }

  Future<void> setNotificationConsent(bool allowed) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_notificationConsentKey, allowed);
  }

  Future<bool> requestPermissions() async {
    if (kIsWeb) return false;
    await initialize();
    if (_disabled) return false;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      final allowed = await android.requestNotificationsPermission() ?? false;
      await setNotificationConsent(allowed);
      if (allowed) await ensureExactAlarmPermission();
      return allowed;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      final allowed =
          await ios.requestPermissions(alert: true, badge: true, sound: true) ??
          false;
      await setNotificationConsent(allowed);
      return allowed;
    }
    return true;
  }

  Future<bool> ensureExactAlarmPermission() async {
    if (kIsWeb) return false;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return true;
    final alreadyAllowed = await android.canScheduleExactNotifications();
    if (alreadyAllowed == true) return true;
    return await android.requestExactAlarmsPermission() ?? false;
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
    } catch (error, stackTrace) {
      // Test runners and unsupported platforms may not register a plugin
      // implementation. Scheduling remains optional and must not block CRUD.
      debugPrint('Reminder notification initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      _disabled = true;
    }
  }

  Future<void> scheduleFor(ScheduleEvent event) async {
    if (kIsWeb) return;
    await initialize();
    if (_disabled) return;
    await cancelFor(event.id);
    if (await notificationConsent == false) return;
    final reminderOffsets = _offsetsFor(event.reminder);
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final exactAllowed = android == null
        ? false
        : await android.canScheduleExactNotifications() ?? false;
    final reminderAnchor = event.type == ScheduleEventType.deadline
        ? event.endsAt
        : event.startsAt;
    for (final offset in reminderOffsets) {
      final scheduledAt = reminderTimeForEvent(event, offset);
      if (!scheduledAt.isAfter(DateTime.now())) continue;
      try {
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
          androidScheduleMode: exactAllowed
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } catch (error, stackTrace) {
        debugPrint('Could not schedule reminder for ${event.id}: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }

  Future<void> cancelFor(String eventId) async {
    if (kIsWeb) return;
    await initialize();
    if (_disabled) return;
    await _plugin.cancel(id: _notificationId(eventId, const Duration(days: 1)));
    await _plugin.cancel(
      id: _notificationId(eventId, const Duration(minutes: 10)),
    );
    await _plugin.cancel(
      id: _notificationId(eventId, const Duration(minutes: 30)),
    );
    await _plugin.cancel(
      id: _notificationId(eventId, const Duration(hours: 1)),
    );
  }

  List<Duration> _offsetsFor(String reminder) {
    if (reminder.contains('1 ngày') && reminder.contains('1 tiếng')) {
      return const [Duration(days: 1), Duration(hours: 1)];
    }
    final match = RegExp(r'(\d+)\s*(phút|tiếng|giờ|ngày)').firstMatch(reminder);
    if (match != null) {
      final amount = int.tryParse(match.group(1)!);
      if (amount == null || amount <= 0) return const [];
      final unit = match.group(2);
      final offset = switch (unit) {
        'phút' => Duration(minutes: amount),
        'tiếng' || 'giờ' => Duration(hours: amount),
        'ngày' => Duration(days: amount),
        _ => Duration.zero,
      };
      return offset == Duration.zero ? const [] : [offset];
    }
    return const [];
  }

  int _notificationId(String eventId, Duration offset) =>
      Object.hash(eventId, offset.inMinutes) & 0x7fffffff;

  String _timeLabel(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
}
