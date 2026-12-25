import 'package:kottab/services/notification_service.dart';
import 'package:kottab/services/reminder_planner.dart';

/// Records every call instead of talking to the notification plugin.
class FakeNotifications extends NotificationService {
  bool available = true;
  bool permissionGranted = true;
  final List<String> calls = [];

  @override
  bool get isAvailable => available;

  @override
  Future<void> init() async => calls.add('init');

  @override
  Future<bool> hasPermission() async => permissionGranted;

  /// What the user answers in the system dialog; null keeps the state.
  bool? answer;

  @override
  Future<bool> requestPermission() async {
    calls.add('permission');
    return permissionGranted = answer ?? permissionGranted;
  }

  /// The last schedule asked for.
  ReminderSchedule reminders = ReminderSchedule.none;

  @override
  Future<void> syncReminders(ReminderSchedule schedule, {bool everything = false}) async {
    reminders = schedule;
    if (schedule.days.isEmpty && schedule.weekly == null) {
      calls.add('cancel');
    } else {
      final at = (schedule.days.firstOrNull ?? schedule.weekly!).at;
      calls.add('schedule ${at.hour}:${at.minute.toString().padLeft(2, '0')}');
    }
  }

  @override
  Future<void> showAchievement(String title, String body) async => calls.add('toast $title');
}
