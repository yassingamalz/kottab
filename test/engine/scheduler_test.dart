import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/services/memorization_rules.dart';
import 'package:kottab/services/scheduler.dart';

void main() {
  const settings = AppSettings(dailyVerseTarget: 10, reviewWindowVerses: 20, oldReviewCycleDays: 5);

  /// Applies a session to the set with [id] inside [sets] (mushaf order list).
  List<VerseSet> apply(List<VerseSet> sets, String id, DateTime at,
      {double q = 0.9, bool old = false}) {
    return [
      for (final s in sets)
        if (s.id == id)
          MemorizationRules.applySession(s, at: at, quality: q, asOldReview: old, oldReviewCycleDays: 5)
        else
          s,
    ];
  }

  List<String> ids(Iterable<dynamic> tasks) => tasks.map((t) => t.set.id as String).toList();

  test('fresh install: only Al-Fatiha is planned, no reviews', () {
    final plan = Scheduler.buildPlan(day: DateTime(2026, 9, 1), allSets: QuranData.allSets(), settings: settings);
    expect(ids(plan.newTasks), ['1:1-7']);
    expect(plan.recentTasks, isEmpty);
    expect(plan.oldTasks, isEmpty);
    expect(plan.progress, 0.0);
  });

  test('daily target 30 plans three sets; the crossing set is not added', () {
    final plan = Scheduler.buildPlan(
      day: DateTime(2026, 9, 1),
      allSets: QuranData.allSets(),
      settings: settings.copyWith(dailyVerseTarget: 30),
    );
    expect(ids(plan.newTasks), ['1:1-7', '2:1-10', '2:11-20']); // 7 + 10 + 10 = 27 ≤ 30
  });

  test('a target smaller than the next set still plans one set', () {
    final plan = Scheduler.buildPlan(
      day: DateTime(2026, 9, 1),
      allSets: QuranData.allSets(),
      settings: settings.copyWith(dailyVerseTarget: 3),
    );
    expect(ids(plan.newTasks), ['1:1-7']);
  });

  test('after today\'s new set is done the new lane is complete', () {
    final sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 9, 1, 9));
    final plan = Scheduler.buildPlan(day: DateTime(2026, 9, 1), allSets: sets, settings: settings);
    expect(plan.newTasks.length, 1);
    expect(plan.newTasks.single.done, isTrue);
    expect(plan.laneProgress(SessionType.newMemorization), 1.0);
    expect(plan.isComplete, isTrue);
  });

  test('day 2: yesterday\'s set is a recent review, Al-Baqarah is new', () {
    final sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 9, 1, 9));
    final plan = Scheduler.buildPlan(day: DateTime(2026, 9, 2), allSets: sets, settings: settings);
    expect(ids(plan.newTasks), ['2:1-10']);
    expect(ids(plan.recentTasks), ['1:1-7']);
    expect(plan.recentTasks.single.done, isFalse);
    expect(plan.oldTasks, isEmpty);
  });

  test('the rolling window keeps the newest 20 ayat; older sets move to the old lane', () {
    var sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 9, 1, 9));
    sets = apply(sets, '2:1-10', DateTime(2026, 9, 2, 9));
    sets = apply(sets, '1:1-7', DateTime(2026, 9, 2, 9, 30)); // recent review
    sets = apply(sets, '2:11-20', DateTime(2026, 9, 3, 9));

    final window = Scheduler.windowSetIds(sets, 20);
    expect(window, {'2:11-20', '2:1-10'});

    final day3 = Scheduler.buildPlan(day: DateTime(2026, 9, 3), allSets: sets, settings: settings);
    expect(ids(day3.recentTasks), ['2:1-10']);
    expect(day3.oldTasks, isEmpty, reason: 'Fatiha left the window on day 3 and is due 5 days after its last review');

    final day7 = Scheduler.buildPlan(day: DateTime(2026, 9, 7), allSets: sets, settings: settings);
    expect(ids(day7.oldTasks), ['1:1-7']);
    expect(day7.oldTasks.single.dueDate, DateTime(2026, 9, 7));
    expect(day7.oldTasks.single.overdueDays(DateTime(2026, 9, 9)), 2);
  });

  test('old review done today stays visible as done; next one follows SM-2', () {
    var sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 9, 1, 9));
    sets = apply(sets, '2:1-10', DateTime(2026, 9, 2, 9));
    sets = apply(sets, '2:11-20', DateTime(2026, 9, 3, 9));
    sets = apply(sets, '1:1-7', DateTime(2026, 9, 7, 9), old: true);
    final day7 = Scheduler.buildPlan(day: DateTime(2026, 9, 7), allSets: sets, settings: settings);
    expect(day7.oldTasks.single.done, isTrue);
    final day8 = Scheduler.buildPlan(day: DateTime(2026, 9, 8), allSets: sets, settings: settings);
    expect(day8.oldTasks, isEmpty);
    final day12 = Scheduler.buildPlan(day: DateTime(2026, 9, 12), allSets: sets, settings: settings);
    expect(ids(day12.oldTasks), ['1:1-7']);
  });

  test('overdue old tasks are ordered most-overdue first', () {
    var sets = QuranData.allSets();
    // Three sets started long ago, reviewed as old at different times.
    sets = apply(sets, '1:1-7', DateTime(2026, 8, 1));
    sets = apply(sets, '2:1-10', DateTime(2026, 8, 2));
    sets = apply(sets, '2:11-20', DateTime(2026, 8, 3));
    sets = apply(sets, '2:21-30', DateTime(2026, 8, 4));
    sets = apply(sets, '2:31-40', DateTime(2026, 8, 5));
    sets = apply(sets, '1:1-7', DateTime(2026, 8, 20), old: true); // due 8/25
    sets = apply(sets, '2:1-10', DateTime(2026, 8, 10), old: true); // due 8/15
    // 2:11-20 was never reviewed → due 5 days after it started (8/8).
    final plan = Scheduler.buildPlan(day: DateTime(2026, 9, 1), allSets: sets, settings: settings);
    expect(ids(plan.oldTasks), ['2:11-20', '2:1-10', '1:1-7']);
  });

  test('laneFor reflects window membership', () {
    var sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 9, 1, 9));
    sets = apply(sets, '2:1-10', DateTime(2026, 9, 2, 9));
    sets = apply(sets, '2:11-20', DateTime(2026, 9, 3, 9));
    VerseSet byId(String id) => sets.firstWhere((s) => s.id == id);
    expect(Scheduler.laneFor(byId('2:21-30'), sets, settings), SessionType.newMemorization);
    expect(Scheduler.laneFor(byId('2:11-20'), sets, settings), SessionType.recentReview);
    expect(Scheduler.laneFor(byId('1:1-7'), sets, settings), SessionType.oldReview);
  });

  test('week projection: 7 days, new material advances, nothing floods', () {
    final sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 9, 1, 9));
    final week = Scheduler.buildWeek(today: DateTime(2026, 9, 1), allSets: sets, settings: settings);
    expect(week.length, 7);
    expect(ids(week[1].newTasks), ['2:1-10']);
    expect(ids(week[2].newTasks), ['2:11-20']);
    expect(ids(week[1].recentTasks), ['1:1-7']);
    for (final day in week) {
      expect(day.totalTasks, lessThanOrEqualTo(6), reason: '${day.date}: ${day.totalTasks} tasks');
    }
    // Fatiha leaves the window on 9/4 (after its 9/3 review) and comes back
    // as an old review 5 days later, on 9/8.
    expect(week.every((d) => !ids(d.oldTasks).contains('1:1-7')), isTrue);
    final tenDays = Scheduler.buildWeek(today: DateTime(2026, 9, 1), allSets: sets, settings: settings, days: 10);
    expect(ids(tenDays[7].oldTasks), ['1:1-7']);
  });
}
