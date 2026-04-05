import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/services.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'package:quiz2_crud_app/models/task.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    tz_data.initializeTimeZones();

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings();
    const linuxSettings = LinuxInitializationSettings(
      defaultActionName: 'Open notification',
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
      linux: linuxSettings,
    );

    try {
      await _plugin.initialize(initSettings);
    } on MissingPluginException {
      _initialized = true;
      return;
    } catch (_) {
      _initialized = true;
      return;
    }

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.requestNotificationsPermission();

    final iosPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    await iosPlugin?.requestPermissions(alert: true, badge: true, sound: true);

    final macPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin
        >();
    await macPlugin?.requestPermissions(alert: true, badge: true, sound: true);

    _initialized = true;
  }

  Future<void> scheduleForTask(Task task) async {
    if (!_initialized || task.id == null || !task.notificationsEnabled) {
      return;
    }

    final now = DateTime.now();
    if (!task.dueAt.isAfter(now)) {
      return;
    }

    final soundLabel = task.notificationSound.toLowerCase();
    final shouldPlaySound = soundLabel != 'silent';

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'task_due_channel',
        'Task Due Reminders',
        channelDescription: 'Alerts for upcoming task deadlines',
        importance: Importance.max,
        priority: Priority.high,
        playSound: shouldPlaySound,
      ),
      iOS: DarwinNotificationDetails(presentSound: shouldPlaySound),
      macOS: DarwinNotificationDetails(presentSound: shouldPlaySound),
      linux: const LinuxNotificationDetails(),
    );

    try {
      await _plugin.zonedSchedule(
        task.id!,
        'Task Reminder',
        '${task.title} is due at ${_formatTime(task.dueAt)}',
        tz.TZDateTime.from(task.dueAt, tz.local),
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: 'task:${task.id}',
      );
    } on MissingPluginException {
      return;
    } catch (_) {
      return;
    }
  }

  Future<void> cancelForTask(int taskId) async {
    try {
      await _plugin.cancel(taskId);
    } on MissingPluginException {
      return;
    } catch (_) {
      return;
    }
  }

  String _formatTime(DateTime value) {
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
