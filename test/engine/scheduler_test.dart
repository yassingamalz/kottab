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

  group('ḥizb pace', () {
    final rub = settings.copyWith(paceUnit: PaceUnit.rub, rubPerDay: 1);

    test('a quarter per day runs to the next rubʿ marker, whole sets, crossing set included', () {
      // Rubʿ 1 is 1:1 – 2:25 (32 ayat); 2:21-30 crosses the marker and is taken.
      final plan = Scheduler.buildPlan(day: DateTime(2026, 9, 1), allSets: QuranData.allSets(), settings: rub);
      expect(ids(plan.newTasks), ['1:1-7', '2:1-10', '2:11-20', '2:21-30']);
      expect(plan.laneVerses(SessionType.newMemorization), 37);
    });

    test('the portion is measured from the first set started today', () {
      var sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 9, 1, 9));
      sets = apply(sets, '2:1-10', DateTime(2026, 9, 1, 9, 10));
      final plan = Scheduler.buildPlan(day: DateTime(2026, 9, 1), allSets: sets, settings: rub);
      expect(ids(plan.newTasks), ['1:1-7', '2:1-10', '2:11-20', '2:21-30']);
      expect(plan.newTasks.where((t) => t.done).length, 2);
    });

    test('the next day starts inside rubʿ 2 and finishes it', () {
      var sets = QuranData.allSets();
      for (final id in ['1:1-7', '2:1-10', '2:11-20', '2:21-30']) {
        sets = apply(sets, id, DateTime(2026, 9, 1, 9));
      }
      // 2:31 is inside rubʿ 2 (2:26 – 2:43): 13 ayat to the marker → two sets.
      final plan = Scheduler.buildPlan(day: DateTime(2026, 9, 2), allSets: sets, settings: rub);
      expect(ids(plan.newTasks), ['2:31-40', '2:41-50']);
    });

    test('a whole ḥizb per day', () {
      final plan = Scheduler.buildPlan(
        day: DateTime(2026, 9, 1),
        allSets: QuranData.allSets(),
        settings: rub.copyWith(rubPerDay: 4),
      );
      // Ḥizb 1 ends at 2:74; 2:71-80 crosses the marker.
      expect(ids(plan.newTasks).last, '2:71-80');
      expect(plan.laneVerses(SessionType.newMemorization), 87);
    });

    test('the ayat pace is untouched: sets that do not fit are left out', () {
      final plan = Scheduler.buildPlan(day: DateTime(2026, 9, 1), allSets: QuranData.allSets(), settings: settings);
      expect(ids(plan.newTasks), ['1:1-7']);
    });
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

    // Live window vs. the window a day is planned with.
    expect(Scheduler.windowSetIds(sets, 20), {'2:11-20', '2:1-10'});
    expect(Scheduler.windowSetIdsAt(sets, 20, DateTime(2026, 9, 3)), {'2:1-10', '1:1-7'},
        reason: 'the set started on day 3 joins the window on day 4');
    expect(Scheduler.windowSetIdsAt(sets, 20, DateTime(2026, 9, 4)), {'2:11-20', '2:1-10'});

    // Day 3: the new set was recorded, but the plan still lists both reviews.
    final day3 = Scheduler.buildPlan(day: DateTime(2026, 9, 3), allSets: sets, settings: settings);
    expect(ids(day3.recentTasks), ['1:1-7', '2:1-10']);
    expect(day3.oldTasks, isEmpty);

    // Day 4: Fatiha has left the window and is due 5 days after its last review.
    final day4 = Scheduler.buildPlan(day: DateTime(2026, 9, 4), allSets: sets, settings: settings);
    expect(ids(day4.recentTasks), ['2:1-10', '2:11-20']);
    expect(day4.oldTasks, isEmpty);

    final day7 = Scheduler.buildPlan(day: DateTime(2026, 9, 7), allSets: sets, settings: settings);
    expect(ids(day7.oldTasks), ['1:1-7']);
    expect(day7.oldTasks.single.dueDate, DateTime(2026, 9, 7));
    expect(day7.oldTasks.single.overdueDays(DateTime(2026, 9, 9)), 2);
  });

  test("recording today's new set first neither drops nor recolours a planned review", () {
    // Sept 13–16 as tested on the phone: Fatiha, then one Baqarah set per day.
    var sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 9, 13, 9));
    sets = apply(sets, '2:1-10', DateTime(2026, 9, 14, 9));
    sets = apply(sets, '1:1-7', DateTime(2026, 9, 14, 9, 30));
    sets = apply(sets, '2:11-20', DateTime(2026, 9, 15, 9));
    sets = apply(sets, '1:1-7', DateTime(2026, 9, 15, 9, 30));
    sets = apply(sets, '2:1-10', DateTime(2026, 9, 15, 9, 40));
    final day16 = DateTime(2026, 9, 16);

    final morning = Scheduler.buildPlan(day: day16, allSets: sets, settings: settings);
    expect(ids(morning.newTasks), ['2:21-30']);
    expect(ids(morning.recentTasks), ['2:1-10', '2:11-20']);
    expect(morning.oldTasks, isEmpty);

    // The new set is recorded before the reviews.
    sets = apply(sets, '2:21-30', DateTime(2026, 9, 16, 9));
    final afterNew = Scheduler.buildPlan(day: day16, allSets: sets, settings: settings);
    expect(afterNew.newTasks.single.done, isTrue);
    expect(ids(afterNew.recentTasks), ['2:1-10', '2:11-20'], reason: '2:1-10 must not vanish');
    expect(afterNew.recentTasks.every((t) => !t.done), isTrue);
    expect(afterNew.oldTasks, isEmpty);
    expect(afterNew.totalTasks, morning.totalTasks);
    expect(afterNew.isComplete, isFalse);

    // Both reviews are then recorded: the day is complete and every task
    // keeps the lane (and colour) it was planned in.
    sets = apply(sets, '2:1-10', DateTime(2026, 9, 16, 9, 30));
    sets = apply(sets, '2:11-20', DateTime(2026, 9, 16, 9, 40));
    final evening = Scheduler.buildPlan(day: day16, allSets: sets, settings: settings);
    expect(evening.isComplete, isTrue);
    expect(ids(evening.recentTasks), ['2:1-10', '2:11-20']);
    expect(evening.oldTasks, isEmpty);

    // Next morning 2:1-10 has left the window; it comes back as an old
    // review 5 days after today's review, not earlier.
    final day17 = Scheduler.buildPlan(day: DateTime(2026, 9, 17), allSets: sets, settings: settings);
    expect(ids(day17.newTasks), ['2:31-40']);
    expect(ids(day17.recentTasks), ['2:11-20', '2:21-30']);
    expect(day17.oldTasks, isEmpty);
    final day21 = Scheduler.buildPlan(day: DateTime(2026, 9, 21), allSets: sets, settings: settings);
    expect(ids(day21.oldTasks), ['1:1-7', '2:1-10'], reason: 'Fatiha (due 9/20) first, then 2:1-10 (due 9/21)');
    expect(day21.oldTasks.last.dueDate, DateTime(2026, 9, 21));
  });

  test('a set reviewed as recent stays in the recent lane after the new set is recorded', () {
    // Sept 15 as on the phone: Fatiha reviewed (recent), then the new set.
    var sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 9, 13, 9));
    sets = apply(sets, '2:1-10', DateTime(2026, 9, 14, 9));
    sets = apply(sets, '1:1-7', DateTime(2026, 9, 14, 9, 30));
    final day15 = DateTime(2026, 9, 15);
    sets = apply(sets, '1:1-7', DateTime(2026, 9, 15, 9));
    sets = apply(sets, '2:1-10', DateTime(2026, 9, 15, 9, 10));
    sets = apply(sets, '2:11-20', DateTime(2026, 9, 15, 9, 20));

    final plan = Scheduler.buildPlan(day: day15, allSets: sets, settings: settings);
    expect(ids(plan.recentTasks), ['1:1-7', '2:1-10']);
    expect(plan.recentTasks.every((t) => t.done), isTrue);
    expect(plan.oldTasks, isEmpty, reason: 'Fatiha was reviewed as recent today and must not be relabelled old');
    expect(plan.laneProgress(SessionType.recentReview), 1.0);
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

  test('laneFor reflects window membership on the given day', () {
    var sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 9, 1, 9));
    sets = apply(sets, '2:1-10', DateTime(2026, 9, 2, 9));
    sets = apply(sets, '2:11-20', DateTime(2026, 9, 3, 9));
    VerseSet byId(String id) => sets.firstWhere((s) => s.id == id);
    final day3 = DateTime(2026, 9, 3, 15);
    final day4 = DateTime(2026, 9, 4, 15);
    expect(Scheduler.laneFor(byId('2:21-30'), sets, settings, day3), SessionType.newMemorization);
    expect(Scheduler.laneFor(byId('2:11-20'), sets, settings, day3), SessionType.newMemorization,
        reason: "started today: still today's new material");
    expect(Scheduler.laneFor(byId('1:1-7'), sets, settings, day3), SessionType.recentReview,
        reason: 'the set started today pushes Fatiha out only from tomorrow');
    expect(Scheduler.laneFor(byId('2:11-20'), sets, settings, day4), SessionType.recentReview);
    expect(Scheduler.laneFor(byId('1:1-7'), sets, settings, day4), SessionType.oldReview);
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
