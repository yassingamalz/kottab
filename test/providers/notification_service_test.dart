import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/services/notification_service.dart';
import 'package:kottab/services/reminder_planner.dart';

/// The real service and the real plugin in Dart; behind the channel stands a
/// small Android that keeps what is scheduled and what is on screen. The
/// plugin compares with the real clock, so dates are relative to today.
class _Android {
  static const _notifications = MethodChannel('dexterous.com/flutter/local_notifications');
  static const _timezone = MethodChannel('flutter_timezone');

  final Map<int, Map<Object?, Object?>> scheduled = {};
  final Map<int, Map<Object?, Object?>> shown = {};
  final List<String> writes = [];
  String zone = 'Africa/Cairo';

  void install() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_timezone, (_) async => zone);
    messenger.setMockMethodCallHandler(_notifications, _handle);
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      messenger.setMockMethodCallHandler(_timezone, null);
      messenger.setMockMethodCallHandler(_notifications, null);
    });
  }

  Future<Object?> _handle(MethodCall call) async {
    final args = call.arguments;
    switch (call.method) {
      case 'initialize':
        return true;
      case 'zonedSchedule':
        final map = args as Map<Object?, Object?>;
        scheduled[map['id']! as int] = map;
        writes.add('schedule ${map['id']}');
      case 'show':
        final map = args as Map<Object?, Object?>;
        shown[map['id']! as int] = map;
        writes.add('show ${map['id']}');
      case 'cancel':
        final id = (args as Map<Object?, Object?>)['id']! as int;
        scheduled.remove(id);
        shown.remove(id);
        writes.add('cancel $id');
      case 'pendingNotificationRequests':
        return [for (final n in scheduled.values) _describe(n)];
      case 'getActiveNotifications':
        return [for (final n in shown.values) _describe(n)];
    }
    return null;
  }

  static Map<String, Object?> _describe(Map<Object?, Object?> n) =>
      {'id': n['id'], 'title': n['title'], 'body': n['body'], 'payload': n['payload']};

  /// The moment came: a dated reminder leaves the schedule for the screen.
  void fire(int id) => shown[id] = scheduled.remove(id)!;
}

Map<Object?, Object?> details(Map<Object?, Object?> call) =>
    call['platformSpecifics']! as Map<Object?, Object?>;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Android android;
  late NotificationService service;
  final today = DateTime.now();
  DateTime day(int offset, {int hour = 20, int minute = 0}) =>
      DateTime(today.year, today.month, today.day + offset, hour, minute);
  Reminder at(DateTime when, [String body = 'وردك اليوم: مراجعتان']) =>
      Reminder(at: when, title: 'كتّاب', body: body);

  /// A moment that has just passed, on its own calendar day.
  final past = DateTime.now().subtract(const Duration(minutes: 1));

  setUp(() async {
    android = _Android()..install();
    service = NotificationService();
    await service.init();
    expect(service.isAvailable, isTrue);
  });

  test('the repeating reminder of the first builds is cancelled on update', () async {
    android.scheduled[NotificationService.legacyReminderId] = {'id': 1, 'title': 'x', 'body': 'قديم'};
    android.shown[NotificationService.legacyReminderId] = {'id': 1, 'title': 'x', 'body': 'قديم'};
    await service.syncReminders(ReminderSchedule(days: [at(day(1))]));
    expect(android.scheduled.keys, [NotificationService.reminderId(day(1))]);
    expect(android.shown, isEmpty);
  });

  test('also when reminders are off', () async {
    android.scheduled[NotificationService.legacyReminderId] = {'id': 1, 'title': 'x', 'body': 'قديم'};
    await service.syncReminders(ReminderSchedule.none);
    expect(android.scheduled, isEmpty);
  });

  test('dated reminders come once and leave at midnight; the last one repeats weekly', () async {
    await service.syncReminders(ReminderSchedule(
      days: [for (var i = 1; i < 14; i++) at(day(i))],
      weekly: at(day(20), 'متى تيسّر لك'),
    ));
    expect(android.scheduled, hasLength(14));
    for (var i = 1; i < 14; i++) {
      final n = android.scheduled[NotificationService.reminderId(day(i))]!;
      expect(n['matchDateTimeComponents'], isNull);
      expect(n['scheduledDateTime'], startsWith(day(i).toIso8601String().substring(0, 16)));
      expect(n['timeZoneName'], 'Africa/Cairo');
    }
    final weekly = android.scheduled[NotificationService.weeklyReminderId]!;
    expect(weekly['matchDateTimeComponents'], DateTimeComponents.dayOfWeekAndTime.index);
    expect(details(weekly)['timeoutAfter'], isNull);
  });

  test('a reminder close to midnight stays for an hour', () async {
    // A January day: no clock change in Cairo.
    final january = DateTime(today.year + 1, 1, 10);
    Future<Object?> timeout(int hour, int minute) async {
      final when = DateTime(january.year, january.month, january.day, hour, minute);
      await service.syncReminders(ReminderSchedule(days: [at(when)]));
      return details(android.scheduled[NotificationService.reminderId(when)]!)['timeoutAfter'];
    }

    expect(await timeout(20, 0), const Duration(hours: 4).inMilliseconds);
    expect(await timeout(23, 45), const Duration(hours: 1).inMilliseconds);
  });

  test('only what changed is written', () async {
    await service.syncReminders(ReminderSchedule(days: [at(day(1)), at(day(2)), at(day(3))]));
    android.writes.clear();
    await service.syncReminders(ReminderSchedule(days: [at(day(1), 'آخر'), at(day(2))]));
    expect(android.writes, [
      'cancel ${NotificationService.reminderId(day(3))}',
      'schedule ${NotificationService.reminderId(day(1))}',
    ]);
  });

  test('a new process finds and clears what an earlier one left', () async {
    await service.syncReminders(ReminderSchedule(days: [at(day(1)), at(day(5))], weekly: at(day(9))));
    final next = NotificationService();
    await next.init();
    await next.syncReminders(ReminderSchedule(days: [at(day(1))]));
    expect(android.scheduled.keys, [NotificationService.reminderId(day(1))]);
  });

  group('on screen already', () {
    final id = NotificationService.reminderId(past);

    setUp(() async {
      android.scheduled[id] = {'id': id, 'title': 'كتّاب', 'body': 'وردك اليوم: مراجعتان', 'payload': '$past'};
      android.fire(id);
    });

    test('the last task takes it down', () async {
      await service.syncReminders(ReminderSchedule(days: [at(day(1))]));
      expect(android.shown, isEmpty);
    });

    test('a part done changes its text without a sound', () async {
      await service.syncReminders(ReminderSchedule(days: [at(past, 'بقيت لك مراجعة واحدة اليوم')]));
      expect(android.shown[id]!['body'], 'بقيت لك مراجعة واحدة اليوم');
      expect(details(android.shown[id]!)['silent'], isTrue);
      expect(details(android.shown[id]!)['timeoutAfter'], isNotNull);
    });

    test('unchanged, it is left alone', () async {
      await service.syncReminders(ReminderSchedule(days: [at(past)]));
      expect(android.writes, isNot(contains('show $id')));
      expect(android.shown, contains(id));
    });

    test('one swiped away does not come back', () async {
      android.shown.clear();
      await service.syncReminders(ReminderSchedule(days: [at(past, 'بقيت لك مراجعة واحدة اليوم')]));
      expect(android.shown, isEmpty);
    });
  });

  test('the time moved to an earlier hour: the later one does not come', () async {
    final id = NotificationService.reminderId(past);
    // Was to come later on the same day.
    android.scheduled[id] = {'id': id, 'title': 'كتّاب', 'body': 'وردك اليوم: مراجعتان', 'payload': 'later'};
    await service.syncReminders(ReminderSchedule(days: [at(past)]));
    expect(android.scheduled, isEmpty);
  });

  test('one that is only running late still comes', () async {
    final id = NotificationService.reminderId(past);
    android.scheduled[id] = {'id': id, 'title': 'كتّاب', 'body': 'وردك اليوم: مراجعتان', 'payload': '$past'};
    await service.syncReminders(ReminderSchedule(days: [at(past)]), everything: true);
    expect(android.scheduled, contains(id));
  });

  test('clock changes: the same hour on the wall all year, in the zone of the day', () async {
    for (var i = 1; i < 366; i += 13) {
      final days = [for (var d = i; d < i + 13; d++) at(day(d))];
      await service.syncReminders(ReminderSchedule(days: days));
      for (final r in days) {
        final n = android.scheduled[NotificationService.reminderId(r.at)]!;
        expect(n['scheduledDateTime'], contains('T20:00'), reason: '$r');
      }
    }
  });

  test('back from another time zone: everything is written again for it', () async {
    final schedule = ReminderSchedule(days: [at(day(1))]);
    await service.syncReminders(schedule);
    android.zone = 'Europe/Rome';
    await service.syncReminders(schedule, everything: true);
    final n = android.scheduled.values.single;
    expect(n['timeZoneName'], 'Europe/Rome');
    expect(n['scheduledDateTime'], contains('T20:00'));
  });
}
