import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';

/// One day's expected plan, as it must appear on the home screen in the
/// morning (before anything is recorded). Ids are task ranges: a set id
/// (`2:10-17`) or the range of a multi-set task (`2:1-25`).
class ExpectedDay {
  final int day;
  final DateTime date;
  final List<String> newTasks;
  final List<String> recent;
  final List<String> old;

  /// Set ids that graduate to *memorized* while this day's tasks are
  /// recorded, keyed by the task that graduates them.
  final Map<String, List<String>> graduates;

  const ExpectedDay(
    this.day,
    this.date, {
    required this.newTasks,
    this.recent = const [],
    this.old = const [],
    this.graduates = const {},
  });

  List<String> get all => [...newTasks, ...recent, ...old];

  String get label => 'day $day (${date.year}-${date.month}-${date.day})';
}

/// The nine-day walkthrough the owner ran on the phone (first on 2026-09-12,
/// re-derived for the rubʿ-aligned sets and the task ranges) — default
/// settings (10 new ayat a day, 20-ayah review group, 5-day old cycle,
/// every day a memorization day), one Baqarah set a day after Al-Fatiha,
/// every task recorded at the modal's default 80 % — written down once so
/// the integration test and the goldens replay exactly the same days.
///
/// How the plan unfolds with the day-fixed window rule:
/// * a set started today is *new* all day and joins the window tomorrow;
/// * Al-Baqarah's first rubʿ is cut into 1–9, 10–17 and 18–25, so the
///   20-ayah window holds three sets (the crossing set is included) and the
///   window's contiguous sets show as **one** recent task («البقرة ١-٢٥»);
/// * a set therefore gets three recent reviews on consecutive days and
///   graduates in the window (Al-Fatiha on day 4, 2:1-9 on day 5, …);
/// * Al-Fatiha leaves the window on day 5 and comes back as an *old*
///   review 5 days after its last review — on day 9.
class Walkthrough {
  Walkthrough(this.h);

  final AppHarness h;

  static final DateTime start = DateTime(2026, 9, 13, 9); // Sunday

  static DateTime dateOf(int day) => DateTime(2026, 9, 12 + day);

  static final List<ExpectedDay> days = [
    ExpectedDay(1, dateOf(1), newTasks: ['1:1-7']),
    ExpectedDay(2, dateOf(2), newTasks: ['2:1-9'], recent: ['1:1-7']),
    ExpectedDay(3, dateOf(3), newTasks: ['2:10-17'], recent: ['1:1-7', '2:1-9']),
    ExpectedDay(4, dateOf(4), newTasks: ['2:18-25'], recent: ['1:1-7', '2:1-17'], graduates: {
      '1:1-7': ['1:1-7'],
    }),
    ExpectedDay(5, dateOf(5), newTasks: ['2:26-34'], recent: ['2:1-25'], graduates: {
      '2:1-25': ['2:1-9'],
    }),
    ExpectedDay(6, dateOf(6), newTasks: ['2:35-43'], recent: ['2:10-34'], graduates: {
      '2:10-34': ['2:10-17'],
    }),
    ExpectedDay(7, dateOf(7), newTasks: ['2:44-51'], recent: ['2:18-43'], graduates: {
      '2:18-43': ['2:18-25'],
    }),
    ExpectedDay(8, dateOf(8), newTasks: ['2:52-59'], recent: ['2:26-51'], graduates: {
      '2:26-51': ['2:26-34'],
    }),
    ExpectedDay(9, dateOf(9), newTasks: ['2:60-67'], recent: ['2:35-59'], old: ['1:1-7'], graduates: {
      '2:35-59': ['2:35-43'],
    }),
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
      for (final id in expected(day).all) {
        h.later();
        final task = store.todayPlan.allTasks.firstWhere((t) => t.id == id, orElse: () => throw StateError('$id is not planned on ${expected(day).label}'));
        await store.recordSession(
          surahId: task.surahId,
          startVerse: task.startVerse,
          endVerse: task.endVerse,
          type: task.lane,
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
