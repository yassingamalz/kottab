import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';

/// One day's expected plan, as it must appear on the home screen in the
/// morning (before anything is recorded).
class ExpectedDay {
  final int day;
  final DateTime date;
  final List<String> newSets;
  final List<String> recent;
  final List<String> old;

  const ExpectedDay(this.day, this.date, {required this.newSets, this.recent = const [], this.old = const []});

  List<String> get all => [...newSets, ...recent, ...old];

  String get label => 'day $day (${date.year}-${date.month}-${date.day})';
}

/// The eight-day walkthrough the owner ran on the phone on 2026-09-12 —
/// default settings (10 new ayat/day, 20-ayah review window, 5-day old
/// cycle), one Baqarah set per day after Al-Fatiha, every task recorded at
/// the modal's default 80 % — written down once so the integration test and
/// the goldens replay exactly the same days.
///
/// How the plan unfolds with the day-fixed window rule:
/// * a set started today is *new* all day and joins the window tomorrow;
/// * the window holds the newest 20 ayat, so from day 4 the third-newest set
///   drops out and comes back as an *old* review 5 days after its last
///   review — Al-Fatiha (last reviewed day 3) is due on day 8;
/// * day 8's old review is Al-Fatiha's third good review: it graduates.
class Walkthrough {
  Walkthrough(this.h);

  final AppHarness h;

  static final DateTime start = DateTime(2026, 9, 13, 9); // Sunday

  static DateTime dateOf(int day) => DateTime(2026, 9, 12 + day);

  static final List<ExpectedDay> days = [
    ExpectedDay(1, dateOf(1), newSets: ['1:1-7']),
    ExpectedDay(2, dateOf(2), newSets: ['2:1-10'], recent: ['1:1-7']),
    ExpectedDay(3, dateOf(3), newSets: ['2:11-20'], recent: ['1:1-7', '2:1-10']),
    ExpectedDay(4, dateOf(4), newSets: ['2:21-30'], recent: ['2:1-10', '2:11-20']),
    ExpectedDay(5, dateOf(5), newSets: ['2:31-40'], recent: ['2:11-20', '2:21-30']),
    ExpectedDay(6, dateOf(6), newSets: ['2:41-50'], recent: ['2:21-30', '2:31-40']),
    ExpectedDay(7, dateOf(7), newSets: ['2:51-60'], recent: ['2:31-40', '2:41-50']),
    ExpectedDay(8, dateOf(8), newSets: ['2:61-70'], recent: ['2:41-50', '2:51-60'], old: ['1:1-7']),
  ];

  static ExpectedDay expected(int day) => days[day - 1];

  /// Fresh install → tutorial (skipped) → name → pace (defaults) → «no
  /// prior knowledge» → home.
  /// Leaves the app on the home screen of day 1.
  Future<void> install({String name = 'ياسين'}) async {
    AppHarness.freshInstall();
    h.now = start;
    await h.launch(onboarding: true);
    await h.tester.tap(find.text('تخطي').first); // tutorial
    await h.settle();
    if (name.isNotEmpty) {
      await h.tester.enterText(find.byType(TextField), name);
      await h.settle();
    }
    await h.tester.tap(find.text('متابعة')); // name → pace
    await h.settle();
    await h.tester.tap(find.text('متابعة')); // pace → prior knowledge question
    await h.settle();
    await h.tester.tap(find.text('لا، أبدأ من الفاتحة')); // → home
    await h.settle();
  }

  /// Brings the app to the morning of [day] (day 1 is the install day):
  /// moves the date forward and either cold-starts the app or brings it
  /// back from the background, alternating so both paths are exercised.
  Future<void> morning(int day, {bool? relaunch}) async {
    if (day > 1) {
      h.nextDay();
      final cold = relaunch ?? day.isEven;
      if (cold) {
        await h.relaunch();
      } else {
        await h.resume();
      }
    }
    h.check('${expected(day).label} morning');
  }

  /// Plays days 1 … [toDay]-1 directly on the store (no UI: fast) and opens
  /// the app on the morning of [toDay]. For tests that only need the state.
  Future<void> fastForward(int toDay, {String name = 'ياسين'}) async {
    AppHarness.freshInstall();
    h.now = start;
    final store = await h.launch();
    await store.setUserName(name);
    await store.repository.setOnboardingDone(true);
    for (var day = 1; day < toDay; day++) {
      if (day > 1) {
        h.nextDay();
        await store.refreshIfDayChanged();
      }
      for (final task in expected(day).all) {
        h.later();
        final set = store.setById(task);
        await store.recordSession(
          surahId: set.surahId,
          startVerse: set.startVerse,
          endVerse: set.endVerse,
          type: store.laneFor(set),
          quality: 0.8,
        );
      }
    }
    if (toDay > 1) h.nextDay();
    await h.relaunch();
  }

  /// Records every task of the day through the UI, in home-screen order.
  Future<List<RecordedStep>> completeDay(int day) async {
    final steps = <RecordedStep>[];
    for (final id in expected(day).all) {
      h.later();
      steps.add(await h.recordTask(id));
      h.check('${expected(day).label} after $id');
    }
    return steps;
  }
}
