import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class ScheduleChangeNotificationService {
  ScheduleChangeNotificationService._();

  static final instance = ScheduleChangeNotificationService._();
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> showDetected(int count) async {
    if (kIsWeb || count <= 0) return;
    try {
      if (!_initialized) {
        await _plugin.initialize(
          settings: const InitializationSettings(
            android: AndroidInitializationSettings('@mipmap/ic_launcher'),
            iOS: DarwinInitializationSettings(),
          ),
        );
        _initialized = true;
      }
      await _plugin.show(
        id: 913042,
        title: 'V-STUDY: Có thay đổi thời khóa biểu',
        body: 'Có $count thông báo lịch đang chờ bạn xác nhận.',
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
}
