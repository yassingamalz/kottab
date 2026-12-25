import 'package:flutter/material.dart' show TimeOfDay, immutable;
import 'package:kottab/models/daily_plan.dart';
import 'package:kottab/services/memorization_rules.dart';
import 'package:kottab/utils/arabic_numbers.dart';

/// One reminder: what it says and the moment (local wall clock) it is for.
@immutable
class Reminder {
  final DateTime at;
  final String title;
  final String body;

  const Reminder({required this.at, required this.title, required this.body});

  @override
  bool operator ==(Object other) =>
      other is Reminder && other.at == at && other.title == title && other.body == body;

  @override
  int get hashCode => Object.hash(at, title, body);

  @override
  String toString() => '$at $body';
}

/// Everything the system should hold: one reminder for each day that has
/// something left, then a gentle one a week for as long as the app stays
/// closed.
class ReminderSchedule {
  /// Dated, at most one a day, in order. The first may be earlier today: it
  /// is on screen already, or was, and is only kept up to date.
  final List<Reminder> days;

  /// Repeats every week from [Reminder.at] on; null when no day would have a
  /// task.
  final Reminder? weekly;

  const ReminderSchedule({this.days = const [], this.weekly});

  static const none = ReminderSchedule();
}

/// Decides on which days a reminder is due and what it says. Pure.
///
/// A scheduled notification runs no code when it appears, so its text is
/// written in advance on the assumption that the app is not opened until
/// then. Every change (a session, the plan, the day, the settings, an
/// import) writes the whole schedule again.
class ReminderPlanner {
  ReminderPlanner._();

  /// Days with a reminder of their own, today included.
  static const int datedDays = 14;

  static const String title = 'كتّاب — وردك اليوم';
  static const String weeklyTitle = 'كتّاب';
  static const String weeklyBody = 'وردك في انتظارك متى تيسّر لك. ابدأ ولو بالقليل.';

  /// [planFor] gives the plan a day will have if nothing is recorded before
  /// it.
  static ReminderSchedule build({
    required DateTime now,
    required TimeOfDay time,
    required DailyPlan Function(DateTime day) planFor,
  }) {
    final today = MemorizationRules.dateOnly(now);
    DateTime at(DateTime day) => DateTime(day.year, day.month, day.day, time.hour, time.minute);

    final days = <Reminder>[];
    for (var i = 0; i < datedDays; i++) {
      final day = MemorizationRules.addDays(today, i);
      final body = bodyFor(planFor(day));
      if (body != null) days.add(Reminder(at: at(day), title: title, body: body));
    }

    // One week after the last dated day, or the first day after that which
    // has a task (with nothing started yet, only the memorization days do).
    Reminder? weekly;
    for (var i = datedDays + 6; i < datedDays + 13; i++) {
      final day = MemorizationRules.addDays(today, i);
      if (planFor(day).isEmpty) continue;
      weekly = Reminder(at: at(day), title: weeklyTitle, body: weeklyBody);
      break;
    }
    return ReminderSchedule(days: days, weekly: weekly);
  }

  /// What is left of [plan]; null when nothing is.
  static String? bodyFor(DailyPlan plan) {
    final hasNew = plan.newTasks.any((t) => !t.done);
    final reviews = [...plan.recentTasks, ...plan.oldTasks].where((t) => !t.done).length;
    if (!hasNew && reviews == 0) return null;
    if (plan.doneTasks == 0) {
      return 'وردك اليوم: ${[
        if (hasNew) 'حفظ جديد',
        if (reviews > 0) ArabicNumbers.formatReviewCount(reviews),
      ].join(' و')}';
    }
    if (!hasNew) return 'بقيت لك ${ArabicNumbers.formatReviewCount(reviews)} اليوم';
    if (reviews == 0) return 'بقي لك الحفظ الجديد اليوم';
    return 'بقي لك اليوم الحفظ الجديد و${ArabicNumbers.formatReviewCount(reviews)}';
  }
}
