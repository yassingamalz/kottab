import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:kottab/utils/app_logger.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Local notifications: a daily reminder at a fixed time and one-off
/// achievement toasts. Safe to call on platforms without support — every
/// method degrades to a no-op after logging.
class NotificationService {
  NotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const int dailyReminderId = 1;
  static const int achievementBaseId = 100;

  static const String _reminderChannelId = 'daily_reminder';
  static const String _achievementChannelId = 'achievements';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  bool _available = false;

  bool get isAvailable => _available;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      tzdata.initializeTimeZones();
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(info.identifier));
      } catch (e) {
        AppLogger.d('Local timezone unavailable, using UTC ($e)', tag: 'notifications');
      }
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_stat_kottab'),
        iOS: DarwinInitializationSettings(),
      );
      _available = await _plugin.initialize(settings) ?? false;
    } catch (e, st) {
      AppLogger.e('Notification init failed', error: e, stackTrace: st);
      _available = false;
    }
  }

  /// Whether the OS shows this app's notifications right now.
  Future<bool> hasPermission() async {
    if (!_available) return false;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) return await android.areNotificationsEnabled() ?? true;
      final ios = _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) return (await ios.checkPermissions())?.isEnabled ?? false;
      return true;
    } catch (e) {
      AppLogger.e('Permission check failed', error: e);
      return true;
    }
  }

  /// Asks the OS for permission (Android 13+ / iOS). Returns the outcome.
  Future<bool> requestPermission() async {
    if (!_available) return false;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        return await android.requestNotificationsPermission() ?? true;
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        return await ios.requestPermissions(alert: true, badge: true, sound: true) ??
            false;
      }
      return true;
    } catch (e) {
      AppLogger.e('Permission request failed', error: e);
      return false;
    }
  }

  /// (Re)schedules the repeating daily reminder at [time].
  Future<void> scheduleDailyReminder(TimeOfDay time) async {
    if (!_available) return;
    try {
      await _plugin.cancel(dailyReminderId);
      await _plugin.zonedSchedule(
        dailyReminderId,
        'كتّاب — موعد الحفظ',
        'حان وقت وردك اليومي من الحفظ والمراجعة',
        _nextInstance(time),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _reminderChannelId,
            'التذكير اليومي',
            channelDescription: 'تذكير يومي بموعد الحفظ والمراجعة',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e, st) {
      AppLogger.e('Scheduling reminder failed', error: e, stackTrace: st);
    }
  }

  Future<void> cancelDailyReminder() async {
    if (!_available) return;
    try {
      await _plugin.cancel(dailyReminderId);
    } catch (e) {
      AppLogger.e('Cancelling reminder failed', error: e);
    }
  }

  Future<void> showAchievement(String title, String body) async {
    if (!_available) return;
    try {
      await _plugin.show(
        achievementBaseId + title.hashCode.abs() % 1000,
        'إنجاز جديد: $title',
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _achievementChannelId,
            'الإنجازات',
            channelDescription: 'إشعار عند فتح إنجاز جديد',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
    } catch (e) {
      AppLogger.e('Showing achievement failed', error: e);
    }
  }

  tz.TZDateTime _nextInstance(TimeOfDay time) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );
    if (!scheduled.isAfter(now)) {
      // The same wall-clock time tomorrow, also when the clocks change.
      scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day + 1, time.hour, time.minute);
    }
    return scheduled;
  }
}
