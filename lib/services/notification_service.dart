import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:kottab/services/reminder_planner.dart';
import 'package:kottab/utils/app_logger.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Local notifications: the reminders of the coming days and one-off
/// achievement toasts. Safe to call on platforms without support — every
/// method degrades to a no-op after logging.
class NotificationService {
  NotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// The reminder of the first builds, repeated every day whatever was done.
  static const int legacyReminderId = 1;
  static const int weeklyReminderId = 2;

  /// One id per day, reused after [_reminderSlots] days.
  static const int reminderBaseId = 10;
  static const int _reminderSlots = 28;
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
      await _readTimezone();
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

  Future<void> _readTimezone() async {
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (e) {
      AppLogger.d('Local timezone unavailable, using UTC ($e)', tag: 'notifications');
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

  /// The id of the reminder of [day].
  static int reminderId(DateTime day) =>
      reminderBaseId +
      DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
          Duration.millisecondsPerDay %
          _reminderSlots;

  static bool _isReminder(int id) =>
      id == weeklyReminderId || (id >= reminderBaseId && id < reminderBaseId + _reminderSlots);

  /// What the system holds, by id; null until the first call, which asks it.
  Map<int, Reminder>? _held;
  Future<void> _queue = Future.value();

  /// Makes the system hold exactly [schedule]: writes what changed, cancels
  /// the rest, and takes down a reminder on screen that no longer applies.
  /// [everything] writes all of it again, for when the clock or the time zone
  /// may have changed outside the app.
  Future<void> syncReminders(ReminderSchedule schedule, {bool everything = false}) =>
      _queue = _queue.then((_) => _sync(schedule, everything));

  Future<void> _sync(ReminderSchedule schedule, bool everything) async {
    if (!_available) return;
    try {
      if (everything) await _readTimezone();
      final held = everything ? null : _held;
      _held = null; // unknown until all of this went through
      final weekly = schedule.weekly;
      final wanted = {
        for (final r in schedule.days) reminderId(r.at): r,
        if (weekly != null) weeklyReminderId: weekly,
      };
      if (held == null) await _plugin.cancel(legacyReminderId);
      final known = held?.keys ??
          {
            for (final n in await _plugin.pendingNotificationRequests()) n.id,
            for (final n in await _shown()) n.id!,
          }.where(_isReminder);
      for (final id in known) {
        if (!wanted.containsKey(id)) await _plugin.cancel(id);
      }
      for (final MapEntry(key: id, value: reminder) in wanted.entries) {
        if (held?[id] == reminder) continue;
        final at = _local(reminder.at);
        if (id == weeklyReminderId) {
          await _plugin.zonedSchedule(id, reminder.title, reminder.body, at, _reminderDetails(),
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime);
        } else if (at.isAfter(tz.TZDateTime.now(tz.local))) {
          await _plugin.zonedSchedule(
              id, reminder.title, reminder.body, at, _reminderDetails(timeout: _untilMidnight(at)),
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle, payload: '${reminder.at}');
        } else {
          await _refreshPast(id, reminder);
        }
      }
      _held = wanted;
    } catch (e, st) {
      AppLogger.e('Scheduling reminders failed', error: e, stackTrace: st);
    }
  }

  /// Today's time has passed. A reminder on screen follows what is left,
  /// without a sound; one the user swiped away stays away. One still waiting
  /// is only right if it is this very one, running late (the system may take
  /// some minutes): otherwise the time was moved, and it goes.
  Future<void> _refreshPast(int id, Reminder reminder) async {
    final waiting = (await _plugin.pendingNotificationRequests()).where((n) => n.id == id).firstOrNull;
    if (waiting != null && waiting.payload == '${reminder.at}' && waiting.body == reminder.body) return;
    final shown = (await _shown()).where((n) => n.id == id).firstOrNull;
    if (waiting != null) await _plugin.cancel(id);
    if (shown == null || (waiting == null && shown.body == reminder.body)) return;
    await _plugin.show(id, reminder.title, reminder.body,
        _reminderDetails(timeout: _untilMidnight(tz.TZDateTime.now(tz.local)), silent: true));
  }

  /// Notifications on screen; none where the system cannot tell.
  Future<List<ActiveNotification>> _shown() async {
    try {
      return [for (final n in await _plugin.getActiveNotifications()) if (n.id != null) n];
    } catch (e) {
      AppLogger.d('Active notifications unavailable ($e)', tag: 'notifications');
      return const [];
    }
  }

  static tz.TZDateTime _local(DateTime at) =>
      tz.TZDateTime(tz.local, at.year, at.month, at.day, at.hour, at.minute);

  /// The text says "today": it leaves the screen when the day is over, but
  /// is up for an hour at least.
  static Duration _untilMidnight(tz.TZDateTime from) {
    final left = tz.TZDateTime(tz.local, from.year, from.month, from.day + 1).difference(from);
    return left < const Duration(hours: 1) ? const Duration(hours: 1) : left;
  }

  static NotificationDetails _reminderDetails({Duration? timeout, bool silent = false}) => NotificationDetails(
        android: AndroidNotificationDetails(
          _reminderChannelId,
          'التذكير اليومي',
          channelDescription: 'تذكير بما بقي من ورد اليوم',
          importance: Importance.high,
          priority: Priority.high,
          timeoutAfter: timeout?.inMilliseconds,
          onlyAlertOnce: silent,
          silent: silent,
        ),
        iOS: DarwinNotificationDetails(presentSound: !silent),
      );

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
}
