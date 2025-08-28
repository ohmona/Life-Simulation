// lib/services/notification_service.dart
import 'dart:io';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();
  static final NotificationService I = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _inited = false;

  static const _channel = AndroidNotificationChannel(
    'focus_channel',
    'Focus & Rest',
    description: 'Notifications for focus/rest phase changes',
    importance: Importance.high,
    playSound: true,
  );

  Future<void> init() async {
    if (_inited) return;

    // Timezone init (needed for Android zonedSchedule)
    tzdata.initializeTimeZones();
    // Robust: default to Europe/Berlin to avoid localized Windows names
    try {
      tz.setLocalLocation(tz.getLocation('Europe/Berlin'));
    } catch (_) {}

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);

    await _plugin.initialize(initSettings);

    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(_channel);
      await android?.requestNotificationsPermission();
    }

    _inited = true;
  }

  Future<void> showNow({
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!Platform.isAndroid) return; // no-op on non-Android
    await _plugin.show(
      0,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          priority: Priority.high,
          importance: Importance.high,
        ),
      ),
      payload: payload,
    );
  }

  /// Android-only scheduled notification. No-op on other platforms.
  Future<int> scheduleAfter({
    required Duration after,
    required String title,
    required String body,
    String? payload,
    int id = 101,
  }) async {
    if (!Platform.isAndroid) return id; // avoid "UnimplementedError" on Windows

    final when = tz.TZDateTime.now(tz.local).add(after);

    await _plugin.zonedSchedule(
      id,
      title,
      body,
      when,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          priority: Priority.high,
          importance: Importance.high,
          category: AndroidNotificationCategory.reminder,
        ),
      ),
      androidAllowWhileIdle: true,
      uiLocalNotificationDateInterpretation:
      UILocalNotificationDateInterpretation.absoluteTime,
      payload: payload,
    );
    return id;
  }

  Future<void> cancel(int id) async {
    if (!Platform.isAndroid) return;
    await _plugin.cancel(id);
  }

  Future<void> cancelAll() async {
    if (!Platform.isAndroid) return;
    await _plugin.cancelAll();
  }
}