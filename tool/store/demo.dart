import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/widgets/mistakes/passage.dart';
import '../../test/support/app_harness.dart';

/// Demo data only: weeks of an invented user, played through the store.
Future<AppHarness> demo(WidgetTester tester, {int days = 27, ThemeMode theme = ThemeMode.light}) async {
  final h = AppHarness(tester, start: DateTime(2026, 11, 22, 17))..device(size: const Size(360, 740));
  tester.view.padding = const FakeViewPadding(top: 28);
  tester.view.viewPadding = const FakeViewPadding(top: 28);
  addTearDown(tester.view.reset);
  AppHarness.freshInstall();
  await h.launch(theme: theme);
  for (var d = 0; d < days; d++) {
    for (final task in [...h.store.todayPlan.allTasks]) {
      h.later();
      await h.store.recordSession(surahId: task.surahId, startVerse: task.startVerse, endVerse: task.endVerse, type: task.lane, quality: const [.9, 1.0, .8, .9][d % 4]);
    }
    h.nextDay(hour: 17);
    await h.store.refreshIfDayChanged();
  }
  await h.launch(theme: theme);
  return h;
}

/// Pictures are decoded outside the test's fake clock.
Future<void> loadPictures(AppHarness h) async {
  await h.settle();
  final images = find.byType(Image, skipOffstage: false).evaluate().toList();
  await h.tester.runAsync(() => Future.wait([for (final e in images) precacheImage((e.widget as Image).image, e)]));
  await h.settle();
}

/// Where word [word] of [ayah] is drawn on the open ayat page.
Offset wordAt(AppHarness h, int ayah, int word) {
  final passage = find.byWidgetPredicate((w) => w is Passage && w.startVerse <= ayah && ayah <= w.endVerse);
  return h.tester.getTopLeft(passage) + h.tester.state<PassageState>(passage).rectOf(ayah, word).center;
}
