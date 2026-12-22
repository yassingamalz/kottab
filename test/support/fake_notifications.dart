import 'package:flutter/material.dart';
import 'package:kottab/services/notification_service.dart';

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

  @override
  Future<void> scheduleDailyReminder(TimeOfDay time) async =>
      calls.add('schedule ${time.hour}:${time.minute.toString().padLeft(2, '0')}');

  @override
  Future<void> cancelDailyReminder() async => calls.add('cancel');

  @override
  Future<void> showAchievement(String title, String body) async => calls.add('toast $title');
}
