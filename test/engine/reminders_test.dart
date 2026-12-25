import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/app_repository.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/settings_provider.dart';
import 'package:kottab/services/memorization_rules.dart';
import 'package:kottab/services/reminder_planner.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_backup.dart';
import '../support/fake_notifications.dart';

/// Which reminders the system is asked to hold, through the real store.
/// Sunday 2026-09-13 is day 1; the reminder is at 20:00.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime now;
  late AppStore store;
  late SettingsProvider settings;
  late FakeNotifications notifications;

  Future<void> launch({Map<String, dynamic>? picked}) async {
    store = AppStore(repository: AppRepository(), clock: () => now);
    await store.load();
    notifications = FakeNotifications();
    settings = SettingsProvider(store, notifications: notifications, backup: FakeBackup(picked));
    await settings.initNotifications();
  }

  List<Reminder> days() => notifications.reminders.days;
  Reminder? on(DateTime day) =>
      days().where((r) => MemorizationRules.isSameDay(r.at, day)).firstOrNull;
  Reminder? today() => on(now);

  Future<void> record(int count) async {
    for (final task in store.todayPlan.allTasks.where((t) => !t.done).take(count).toList()) {
      now = now.add(const Duration(minutes: 5));
      await store.recordSession(
          surahId: task.surahId,
          startVerse: task.startVerse,
          endVerse: task.endVerse,
          type: task.lane,
          quality: 0.8);
    }
  }

  Future<void> recordAll() => record(1000);

  Future<void> nextDay({int hour = 9}) async {
    now = DateTime(now.year, now.month, now.day + 1, hour);
    await store.refreshIfDayChanged();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 9, 13, 9);
    await launch();
  });

  test('a fresh day: what the day holds, at the chosen time', () {
    expect(today()!.at, DateTime(2026, 9, 13, 20));
    expect(today()!.body, 'وردك اليوم: حفظ جديد');
  });

  test('finished before the time: none today, tomorrow says what tomorrow holds', () async {
    await recordAll();
    expect(store.todayPlan.isComplete, isTrue);
    expect(today(), isNull);
    expect(on(DateTime(2026, 9, 14))!.body, 'وردك اليوم: حفظ جديد ومراجعة واحدة');
  });

  test('finished after the time: today is taken down', () async {
    now = DateTime(2026, 9, 13, 21);
    await launch();
    // Kept in the schedule while something is left, so that the one on
    // screen can follow (see notification_service_test.dart) …
    expect(today()!.at.isBefore(now), isTrue);
    await recordAll();
    // … and gone with the last task.
    expect(today(), isNull);
  });

  test('a part done: the reminder says what is left', () async {
    for (var i = 0; i < 8; i++) {
      await recordAll();
      await nextDay();
    }
    // Day 9 of the walkthrough: new, one recent and one old review.
    expect(today()!.body, 'وردك اليوم: حفظ جديد ومراجعتان');
    await record(1); // the new part
    expect(today()!.body, 'بقيت لك مراجعتان اليوم');
    await record(1);
    expect(today()!.body, 'بقيت لك مراجعة واحدة اليوم');
    await record(1);
    expect(today(), isNull);
  });

  test('reviews first: the new part is what is left', () async {
    await recordAll();
    await nextDay();
    await store.recordSession(
        surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.recentReview, quality: 0.8);
    expect(today()!.body, 'بقي لك الحفظ الجديد اليوم');
  });

  test('a rest day has a reminder only for its reviews', () async {
    // Nothing started: a day without new material has no task at all.
    await store.updateSettings((s) => s.copyWith(memorizationDays: {DateTime.sunday}));
    expect([for (final r in days()) r.at], [DateTime(2026, 9, 13, 20), DateTime(2026, 9, 20, 20)]);
    expect(notifications.reminders.weekly!.at.weekday, DateTime.sunday);

    await recordAll();
    expect(on(DateTime(2026, 9, 14))!.body, 'وردك اليوم: مراجعة واحدة');
  });

  test('review only with nothing to review: silence', () async {
    await store.updateSettings((s) => s.copyWith(memorizationDays: {}));
    expect(days(), isEmpty);
    expect(notifications.reminders.weekly, isNull);
  });

  test('away: two weeks of reminders, then one a week', () async {
    await recordAll();
    expect(days().first.at, DateTime(2026, 9, 14, 20));
    expect(days().last.at, DateTime(2026, 9, 26, 20));
    expect(days(), hasLength(13));
    expect(notifications.reminders.weekly!.at, DateTime(2026, 10, 3, 20));

    // Each says what that day's plan really is, without the app in between.
    final promised = {for (final r in days()) r.at: r.body};
    for (final MapEntry(key: at, value: body) in promised.entries) {
      now = at;
      final later = AppStore(repository: AppRepository(), clock: () => now);
      await later.load();
      expect(ReminderPlanner.bodyFor(later.todayPlan), body, reason: '$at');
    }
  });

  test('back after some days: a full schedule again', () async {
    await recordAll();
    now = DateTime(2026, 9, 18, 9);
    await store.refreshIfDayChanged();
    expect(days().first.at, DateTime(2026, 9, 18, 20));
    expect(days(), hasLength(ReminderPlanner.datedDays));
  });

  test('another time moves all of them', () async {
    await settings.setReminderTime(const TimeOfDay(hour: 6, minute: 30));
    expect(days().every((r) => r.at.hour == 6 && r.at.minute == 30), isTrue);
    expect(notifications.reminders.weekly!.at.hour, 6);
  });

  test('either switch off: nothing is held; on again: all of it', () async {
    await settings.setReminderEnabled(false);
    expect(days(), isEmpty);
    expect(notifications.reminders.weekly, isNull);
    await settings.setReminderEnabled(true);
    expect(days(), isNotEmpty);
    await settings.setNotificationsEnabled(false);
    expect(days(), isEmpty);
    expect(notifications.reminders.weekly, isNull);
  });

  test('a change of the plan, prior knowledge, an import and a reset are followed', () async {
    await recordAll();
    expect(today(), isNull);
    final backup = store.exportJson();

    await store.updateSettings((s) => s.copyWith(dailyVerseTarget: 30));
    expect(today()!.body, 'بقي لك الحفظ الجديد اليوم');

    await store.applyPriorKnowledge({2: 286});
    expect(on(DateTime(2026, 9, 14))!.body, startsWith('وردك اليوم: حفظ جديد و'));
    expect(on(DateTime(2026, 9, 14))!.body, isNot('وردك اليوم: حفظ جديد ومراجعة واحدة'));

    await launch(picked: backup);
    await settings.importData();
    expect(today(), isNull);
    expect(on(DateTime(2026, 9, 14))!.body, 'وردك اليوم: حفظ جديد ومراجعة واحدة');

    await settings.resetAllData();
    expect(today()!.body, 'وردك اليوم: حفظ جديد');
  });

  test('what changes no plan asks the system for nothing', () async {
    notifications.calls.clear();
    await settings.setUserName('ياسين');
    expect(notifications.calls, isEmpty);
  });

  test('the dates stay on the wall clock through a whole year', () {
    // CI repeats this in zones that change their clocks.
    for (var i = 0; i < 365; i++) {
      now = DateTime(2026, 9, 13 + i, 9);
      final schedule = ReminderPlanner.build(
          now: now, time: const TimeOfDay(hour: 20, minute: 0), planFor: store.planIfUntouched);
      expect(schedule.days, hasLength(ReminderPlanner.datedDays));
      for (var d = 0; d < schedule.days.length; d++) {
        expect(schedule.days[d].at, DateTime(now.year, now.month, now.day + d, 20));
      }
    }
  });
}
