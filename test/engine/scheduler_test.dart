import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/daily_plan.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/services/memorization_rules.dart';
import 'package:kottab/services/scheduler.dart';

/// Al-Baqarah's sets follow the rubʿ markers: 1–9, 10–17, 18–25 | 26–34,
/// 35–43 | 44–51, 52–59 | 60–67, 68–74 | … (see `quran_data_test.dart`).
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

  /// Task ranges: a set id, or the range of a multi-set task.
  List<String> ids(Iterable<PlannedTask> tasks) => tasks.map((t) => t.id).toList();

  test('fresh install: only Al-Fatiha is planned, no reviews', () {
    final plan = Scheduler.buildPlan(day: DateTime(2026, 9, 1), allSets: QuranData.allSets(), settings: settings);
    expect(ids(plan.newTasks), ['1:1-7']);
    expect(plan.recentTasks, isEmpty);
    expect(plan.oldTasks, isEmpty);
    expect(plan.progress, 0.0);
  });

  test('the day\'s portion is the run closest to the target, one task per surah', () {
    // 7 → 16 → 24 → 32: 32 is closer to 30 than 24, so 2:18-25 is taken.
    final plan = Scheduler.buildPlan(
      day: DateTime(2026, 9, 1),
      allSets: QuranData.allSets(),
      settings: settings.copyWith(dailyVerseTarget: 30),
    );
    expect(ids(plan.newTasks), ['1:1-7', '2:1-25']);
    expect(plan.newTasks.last.sets.map((s) => s.id), ['2:1-9', '2:10-17', '2:18-25']);
    expect(plan.laneVerses(SessionType.newMemorization), 32);
  });

  test('a target smaller than the next set still plans one set', () {
    final plan = Scheduler.buildPlan(
      day: DateTime(2026, 9, 1),
      allSets: QuranData.allSets(),
      settings: settings.copyWith(dailyVerseTarget: 3),
    );
    expect(ids(plan.newTasks), ['1:1-7']);
  });

  test('the closest run wins: 20 ayat from Al-Baqarah is one 17-ayah task', () {
    final sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 8, 1));
    final plan = Scheduler.buildPlan(
      day: DateTime(2026, 9, 1),
      allSets: sets,
      settings: settings.copyWith(dailyVerseTarget: 20, reviewWindowVerses: 5),
    );
    expect(ids(plan.newTasks), ['2:1-17'], reason: '9 → 17 (3 short) → 25 (5 over)');
    expect(plan.newTasks.single.verseCount, 17);
  });

  group('memorization days', () {
    final weekdaysOnly = settings.copyWith(memorizationDays: {DateTime.monday, DateTime.wednesday});
    final sunday = DateTime(2026, 9, 13);

    test('no new material is planned on an off day; reviews go on', () {
      var sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 9, 11, 9)); // Friday
      final offDay = Scheduler.buildPlan(day: sunday, allSets: sets, settings: weekdaysOnly);
      expect(offDay.newTasks, isEmpty);
      expect(ids(offDay.recentTasks), ['1:1-7']);
      final monday = Scheduler.buildPlan(day: DateTime(2026, 9, 14), allSets: sets, settings: weekdaysOnly);
      expect(ids(monday.newTasks), ['2:1-9']);

      // A set the user starts on an off day is still that day's (done) new task.
      sets = apply(sets, '2:1-9', DateTime(2026, 9, 13, 10));
      final recorded = Scheduler.buildPlan(day: sunday, allSets: sets, settings: weekdaysOnly);
      expect(ids(recorded.newTasks), ['2:1-9']);
      expect(recorded.newTasks.single.done, isTrue);
    });

    test('the week projection follows the memorization days', () {
      final week = Scheduler.buildWeek(today: sunday, allSets: QuranData.allSets(), settings: weekdaysOnly);
      expect(week.map((d) => ids(d.newTasks)), [
        [], // Sun
        ['1:1-7'], // Mon
        [], // Tue: Al-Fatiha is a recent review only
        ['2:1-9'], // Wed
        [], [], [], // Thu … Sat
      ]);
      expect(ids(week[2].recentTasks), ['1:1-7']);
      expect(ids(week[6].recentTasks), ['1:1-7', '2:1-9']);
    });

    test('no memorization day at all means review only', () {
      final reviewOnly = settings.copyWith(memorizationDays: {});
      expect(Scheduler.buildPlan(day: sunday, allSets: QuranData.allSets(), settings: reviewOnly).isEmpty, isTrue);
      final sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 9, 12, 9));
      final plan = Scheduler.buildPlan(day: sunday, allSets: sets, settings: reviewOnly);
      expect(plan.newTasks, isEmpty);
      expect(ids(plan.recentTasks), ['1:1-7']);
    });
  });

  group('ḥizb pace', () {
    final rub = settings.copyWith(paceUnit: PaceUnit.rub, rubPerDay: 1, reviewWindowRubs: 1);

    test('a quarter a day runs exactly to the rubʿ marker, one task per surah', () {
      // Rubʿ 1 is 1:1 – 2:25 (32 ayat).
      final plan = Scheduler.buildPlan(day: DateTime(2026, 9, 1), allSets: QuranData.allSets(), settings: rub);
      expect(ids(plan.newTasks), ['1:1-7', '2:1-25']);
      expect(plan.laneVerses(SessionType.newMemorization), 32);
    });

    test('several quarters a day are one task per quarter', () {
      final half = Scheduler.buildPlan(
        day: DateTime(2026, 9, 1),
        allSets: QuranData.allSets(),
        settings: rub.copyWith(rubPerDay: 2),
      );
      expect(ids(half.newTasks), ['1:1-7', '2:1-25', '2:26-43']);
      expect(half.laneVerses(SessionType.newMemorization), 50);

      // Ḥizb 1 ends at 2:74.
      final whole = Scheduler.buildPlan(
        day: DateTime(2026, 9, 1),
        allSets: QuranData.allSets(),
        settings: rub.copyWith(rubPerDay: 4),
      );
      expect(ids(whole.newTasks), ['1:1-7', '2:1-25', '2:26-43', '2:44-59', '2:60-74']);
      expect(whole.laneVerses(SessionType.newMemorization), 81);
    });

    test('the portion is measured from the first set started today', () {
      var sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 9, 1, 9));
      sets = apply(sets, '2:1-9', DateTime(2026, 9, 1, 9, 10));
      final plan = Scheduler.buildPlan(day: DateTime(2026, 9, 1), allSets: sets, settings: rub);
      expect(ids(plan.newTasks), ['1:1-7', '2:1-9', '2:10-25']);
      expect(plan.newTasks.map((t) => t.done), [true, true, false]);
      expect(plan.laneVerses(SessionType.newMemorization), 32);
    });

    test('the next day finishes the quarter it starts in', () {
      var sets = QuranData.allSets();
      for (final id in ['1:1-7', '2:1-9', '2:10-17', '2:18-25']) {
        sets = apply(sets, id, DateTime(2026, 9, 1, 9));
      }
      final plan = Scheduler.buildPlan(day: DateTime(2026, 9, 2), allSets: sets, settings: rub);
      expect(ids(plan.newTasks), ['2:26-43']);
    });

    test('the review group is the last quarter(s) started, whole and never split', () {
      var sets = QuranData.allSets();
      for (final id in ['1:1-7', '2:1-9', '2:10-17', '2:18-25']) {
        sets = apply(sets, id, DateTime(2026, 9, 1, 9));
      }
      for (final id in ['2:26-34', '2:35-43']) {
        sets = apply(sets, id, DateTime(2026, 9, 2, 9));
      }
      final day3 = Scheduler.buildPlan(day: DateTime(2026, 9, 3), allSets: sets, settings: rub);
      expect(ids(day3.recentTasks), ['2:26-43'], reason: 'one quarter: rubʿ 2');
      expect(ids(day3.newTasks), ['2:44-59']);
      expect(day3.oldTasks, isEmpty, reason: 'rubʿ 1 left the window; due 5 days after it was last seen');

      final two = Scheduler.buildPlan(day: DateTime(2026, 9, 3), allSets: sets, settings: rub.copyWith(reviewWindowRubs: 2));
      expect(ids(two.recentTasks), ['1:1-7', '2:1-25', '2:26-43'], reason: 'two quarters, cut at the surah and the rubʿ');
      expect(Scheduler.windowSetIds(sets, rub).length, 2);
      expect(Scheduler.windowSetIds(sets, rub.copyWith(reviewWindowRubs: 2)).length, 6);
    });

    test('old-lane tasks stop at the rubʿ markers', () {
      var sets = QuranData.allSets();
      for (final id in ['1:1-7', '2:1-9', '2:10-17', '2:18-25', '2:26-34', '2:35-43', '2:44-51', '2:52-59']) {
        sets = apply(sets, id, DateTime(2026, 8, 1, 9));
      }
      sets = apply(sets, '2:60-67', DateTime(2026, 8, 20, 9)); // rubʿ 4: the window
      final plan = Scheduler.buildPlan(day: DateTime(2026, 9, 1), allSets: sets, settings: rub);
      expect(ids(plan.oldTasks), ['1:1-7', '2:1-25', '2:26-43', '2:44-59']);
      expect(ids(plan.recentTasks), ['2:60-67']);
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
    expect(ids(plan.newTasks), ['2:1-9']);
    expect(ids(plan.recentTasks), ['1:1-7']);
    expect(plan.recentTasks.single.done, isFalse);
    expect(plan.oldTasks, isEmpty);
  });

  test('the rolling window keeps the newest 20 ayat in whole sets; older sets move to the old lane', () {
    var sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 9, 1, 9));
    sets = apply(sets, '2:1-9', DateTime(2026, 9, 2, 9));
    sets = apply(sets, '1:1-7', DateTime(2026, 9, 2, 9, 30)); // recent review
    sets = apply(sets, '2:10-17', DateTime(2026, 9, 3, 9));

    // Live window vs. the window a day is planned with.
    expect(Scheduler.windowSetIds(sets, settings), {'2:10-17', '2:1-9', '1:1-7'},
        reason: '8 + 9 = 17 < 20: the crossing set is included');
    expect(Scheduler.windowSetIdsAt(sets, settings, DateTime(2026, 9, 3)), {'2:1-9', '1:1-7'},
        reason: 'the set started on day 3 joins the window on day 4');

    // Day 3: the new set was recorded, but the plan still lists both reviews.
    final day3 = Scheduler.buildPlan(day: DateTime(2026, 9, 3), allSets: sets, settings: settings);
    expect(ids(day3.recentTasks), ['1:1-7', '2:1-9']);
    expect(day3.oldTasks, isEmpty);

    // Day 4: the two Baqarah sets are one continuous task.
    final day4 = Scheduler.buildPlan(day: DateTime(2026, 9, 4), allSets: sets, settings: settings);
    expect(ids(day4.recentTasks), ['1:1-7', '2:1-17']);
    expect(day4.recentTasks.last.sets.map((s) => s.id), ['2:1-9', '2:10-17']);
    expect(day4.oldTasks, isEmpty);

    // Day 5: 2:18-25 pushed Al-Fatiha out; it is due 5 days after its last review.
    sets = apply(sets, '2:18-25', DateTime(2026, 9, 4, 9));
    final day5 = Scheduler.buildPlan(day: DateTime(2026, 9, 5), allSets: sets, settings: settings);
    expect(ids(day5.recentTasks), ['2:1-25']);
    expect(day5.oldTasks, isEmpty);
    final day7 = Scheduler.buildPlan(day: DateTime(2026, 9, 7), allSets: sets, settings: settings);
    expect(ids(day7.oldTasks), ['1:1-7']);
    expect(day7.oldTasks.single.dueDate, DateTime(2026, 9, 7));
    expect(day7.oldTasks.single.overdueDays(DateTime(2026, 9, 9)), 2);
  });

  test("recording today's new set first neither drops nor recolours a planned review", () {
    // Sept 13–16 as tested on the phone: Fatiha, then one Baqarah set per day.
    var sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 9, 13, 9));
    sets = apply(sets, '2:1-9', DateTime(2026, 9, 14, 9));
    sets = apply(sets, '1:1-7', DateTime(2026, 9, 14, 9, 30));
    sets = apply(sets, '2:10-17', DateTime(2026, 9, 15, 9));
    sets = apply(sets, '1:1-7', DateTime(2026, 9, 15, 9, 30));
    sets = apply(sets, '2:1-9', DateTime(2026, 9, 15, 9, 40));
    final day16 = DateTime(2026, 9, 16);

    final morning = Scheduler.buildPlan(day: day16, allSets: sets, settings: settings);
    expect(ids(morning.newTasks), ['2:18-25']);
    expect(ids(morning.recentTasks), ['1:1-7', '2:1-17']);
    expect(morning.oldTasks, isEmpty);

    // The new set is recorded before the reviews.
    sets = apply(sets, '2:18-25', DateTime(2026, 9, 16, 9));
    final afterNew = Scheduler.buildPlan(day: day16, allSets: sets, settings: settings);
    expect(afterNew.newTasks.single.done, isTrue);
    expect(ids(afterNew.recentTasks), ['1:1-7', '2:1-17'], reason: 'the reviews must not vanish');
    expect(afterNew.recentTasks.every((t) => !t.done), isTrue);
    expect(afterNew.oldTasks, isEmpty);
    expect(afterNew.totalTasks, morning.totalTasks);
    expect(afterNew.isComplete, isFalse);

    // Both reviews are then recorded (the Baqarah task as one session over
    // its two sets): the day is complete and every task keeps its lane.
    sets = apply(sets, '1:1-7', DateTime(2026, 9, 16, 9, 30));
    sets = apply(sets, '2:1-9', DateTime(2026, 9, 16, 9, 40));
    sets = apply(sets, '2:10-17', DateTime(2026, 9, 16, 9, 40));
    final evening = Scheduler.buildPlan(day: day16, allSets: sets, settings: settings);
    expect(evening.isComplete, isTrue);
    expect(ids(evening.recentTasks), ['1:1-7', '2:1-17']);
    expect(evening.oldTasks, isEmpty);

    // Next morning Al-Fatiha has left the window; it comes back as an old
    // review 5 days after today's review, not earlier.
    final day17 = Scheduler.buildPlan(day: DateTime(2026, 9, 17), allSets: sets, settings: settings);
    expect(ids(day17.newTasks), ['2:26-34']);
    expect(ids(day17.recentTasks), ['2:1-25']);
    expect(day17.oldTasks, isEmpty);
    final day21 = Scheduler.buildPlan(day: DateTime(2026, 9, 21), allSets: sets, settings: settings);
    expect(ids(day21.oldTasks), ['1:1-7']);
    expect(day21.oldTasks.single.dueDate, DateTime(2026, 9, 21));
    expect(ids(day21.recentTasks), ['2:1-25'], reason: 'nothing new was started: the window did not move');
  });

  test('a set reviewed as recent stays in the recent lane after the new set is recorded', () {
    // Sept 15 as on the phone: Fatiha reviewed (recent), then the new set.
    var sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 9, 13, 9));
    sets = apply(sets, '2:1-9', DateTime(2026, 9, 14, 9));
    sets = apply(sets, '1:1-7', DateTime(2026, 9, 14, 9, 30));
    final day15 = DateTime(2026, 9, 15);
    sets = apply(sets, '1:1-7', DateTime(2026, 9, 15, 9));
    sets = apply(sets, '2:1-9', DateTime(2026, 9, 15, 9, 10));
    sets = apply(sets, '2:10-17', DateTime(2026, 9, 15, 9, 20));

    final plan = Scheduler.buildPlan(day: day15, allSets: sets, settings: settings);
    expect(ids(plan.recentTasks), ['1:1-7', '2:1-9']);
    expect(plan.recentTasks.every((t) => t.done), isTrue);
    expect(plan.oldTasks, isEmpty, reason: 'Fatiha was reviewed as recent today and must not be relabelled old');
    expect(plan.laneProgress(SessionType.recentReview), 1.0);
  });

  test('a partly recorded task splits into its done and pending parts', () {
    var sets = apply(QuranData.allSets(), '2:1-9', DateTime(2026, 9, 1, 9));
    sets = apply(sets, '2:10-17', DateTime(2026, 9, 2, 9));
    sets = apply(sets, '2:18-25', DateTime(2026, 9, 3, 9));
    final morning = Scheduler.buildPlan(day: DateTime(2026, 9, 5), allSets: sets, settings: settings);
    expect(ids(morning.recentTasks), ['2:1-25']);

    sets = apply(sets, '2:1-9', DateTime(2026, 9, 5, 9));
    final afterPart = Scheduler.buildPlan(day: DateTime(2026, 9, 5), allSets: sets, settings: settings);
    expect(afterPart.recentTasks.map((t) => (t.id, t.done)), [('2:1-9', true), ('2:10-25', false)]);
  });

  test('old review done today stays visible as done; next one follows SM-2', () {
    var sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 9, 1, 9));
    sets = apply(sets, '2:1-9', DateTime(2026, 9, 2, 9));
    sets = apply(sets, '2:10-17', DateTime(2026, 9, 3, 9));
    sets = apply(sets, '2:18-25', DateTime(2026, 9, 4, 9));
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
    // Five sets started long ago; the newest three are the window.
    sets = apply(sets, '1:1-7', DateTime(2026, 8, 1));
    sets = apply(sets, '2:1-9', DateTime(2026, 8, 2));
    sets = apply(sets, '2:10-17', DateTime(2026, 8, 3));
    sets = apply(sets, '2:18-25', DateTime(2026, 8, 4));
    sets = apply(sets, '2:26-34', DateTime(2026, 8, 5));
    sets = apply(sets, '1:1-7', DateTime(2026, 8, 20), old: true); // due 8/25
    sets = apply(sets, '2:1-9', DateTime(2026, 8, 10), old: true); // due 8/15
    final plan = Scheduler.buildPlan(day: DateTime(2026, 9, 1), allSets: sets, settings: settings);
    expect(ids(plan.oldTasks), ['2:1-9', '1:1-7']);
    expect(plan.oldTasks.first.dueDate, DateTime(2026, 8, 15));
  });

  test('contiguous due sets are one task; ayat-pace old tasks close at the review-group size', () {
    var sets = QuranData.allSets();
    for (final id in ['1:1-7', '2:1-9', '2:10-17', '2:18-25', '2:26-34', '2:35-43', '2:44-51', '2:52-59']) {
      sets = apply(sets, id, DateTime(2026, 8, 1, 9));
    }
    sets = apply(sets, '2:60-67', DateTime(2026, 8, 20, 9)); // the window
    sets = apply(sets, '2:68-74', DateTime(2026, 8, 20, 9));
    sets = apply(sets, '2:75-83', DateTime(2026, 8, 20, 9));
    final plan = Scheduler.buildPlan(day: DateTime(2026, 9, 1), allSets: sets, settings: settings);
    expect(ids(plan.oldTasks), ['1:1-7', '2:1-25', '2:26-51', '2:52-59'],
        reason: 'a task closes once it holds 20 ayat, on whole sets');
    expect(plan.oldTasks[1].verseCount, 25);
    expect(plan.oldTasks[2].sets.map((s) => s.id), ['2:26-34', '2:35-43', '2:44-51']);
    expect(plan.oldTasks.every((t) => t.dueDate == DateTime(2026, 8, 6)), isTrue);
    expect(ids(plan.recentTasks), ['2:60-83']);
  });

  test('laneFor reflects window membership on the given day', () {
    var sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 9, 1, 9));
    sets = apply(sets, '2:1-9', DateTime(2026, 9, 2, 9));
    sets = apply(sets, '2:10-17', DateTime(2026, 9, 3, 9));
    VerseSet byId(String id) => sets.firstWhere((s) => s.id == id);
    final day3 = DateTime(2026, 9, 3, 15);
    final day4 = DateTime(2026, 9, 4, 15);
    expect(Scheduler.laneFor(byId('2:18-25'), sets, settings, day3), SessionType.newMemorization);
    expect(Scheduler.laneFor(byId('2:10-17'), sets, settings, day3), SessionType.newMemorization,
        reason: "started today: still today's new material");
    expect(Scheduler.laneFor(byId('1:1-7'), sets, settings, day3), SessionType.recentReview,
        reason: 'the set started today pushes Fatiha out only from tomorrow');
    expect(Scheduler.laneFor(byId('2:10-17'), sets, settings, day4), SessionType.recentReview);
    expect(Scheduler.laneFor(byId('1:1-7'), sets, settings, day4), SessionType.recentReview,
        reason: '8 + 9 < 20: Fatiha is the crossing set');

    sets = apply(sets, '2:18-25', DateTime(2026, 9, 4, 9));
    expect(Scheduler.laneFor(byId('1:1-7'), sets, settings, DateTime(2026, 9, 5, 15)), SessionType.oldReview);
  });

  test('week projection: 7 days, new material advances, nothing floods', () {
    final sets = apply(QuranData.allSets(), '1:1-7', DateTime(2026, 9, 1, 9));
    final week = Scheduler.buildWeek(today: DateTime(2026, 9, 1), allSets: sets, settings: settings);
    expect(week.length, 7);
    expect(ids(week[1].newTasks), ['2:1-9']);
    expect(ids(week[2].newTasks), ['2:10-17']);
    expect(ids(week[1].recentTasks), ['1:1-7']);
    expect(ids(week[3].recentTasks), ['1:1-7', '2:1-17']);
    expect(ids(week[4].recentTasks), ['2:1-25']);
    for (final day in week) {
      expect(day.totalTasks, lessThanOrEqualTo(4), reason: '${day.date}: ${day.totalTasks} tasks');
    }
    // Fatiha leaves the window on 9/5 (after its 9/4 review) and comes back
    // as an old review 5 days later, on 9/9.
    expect(week.every((d) => !ids(d.oldTasks).contains('1:1-7')), isTrue);
    final tenDays = Scheduler.buildWeek(today: DateTime(2026, 9, 1), allSets: sets, settings: settings, days: 10);
    expect(ids(tenDays[8].oldTasks), ['1:1-7']);
  });
}
