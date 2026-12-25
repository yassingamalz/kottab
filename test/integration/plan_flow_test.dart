import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/models/memorization_order.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/screens/plan/order_screen.dart';

import '../support/app_harness.dart';
import '../support/walkthrough.dart';

/// The plan page and the order of memorization, on a small phone.
void main() {
  Future<void> tap(AppHarness h, Finder f) async {
    if (f.evaluate().isEmpty) await h.tester.scrollUntilVisible(f, 100, scrollable: find.byType(Scrollable).last);
    await h.tester.ensureVisible(f);
    await h.settle();
    await h.tester.tap(f);
    await h.settle();
  }

  Future<void> openOrder(AppHarness h) async {
    await h.openTab('الجدول');
    await tap(h, find.text('خطة الحفظ'));
    await tap(h, find.text('ترتيب الحفظ'));
    expect(find.byType(OrderScreen), findsOneWidget);
  }

  testWidgets('first run: «لا، وأختار من أين أبدأ» starts with the thirtieth juz', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device(textScale: 1.3);
    AppHarness.freshInstall();
    await h.launch(onboarding: true);
    await tap(h, find.text('تخطي').first);
    await tap(h, find.text('متابعة'));
    await tap(h, find.text('متابعة'));
    await tap(h, find.text('لا، وأختار من أين أبدأ'));
    // Backing out stays on the question.
    await tap(h, find.byType(BackButton));
    await tap(h, find.text('لا، وأختار من أين أبدأ'));
    await tap(h, find.text('جزء عمّ أولًا'));
    expect(find.text('سورة الناس'), findsOneWidget, reason: 'shown before confirming');
    expect(find.text('سورة الفاتحة'), findsOneWidget, reason: 'and what follows');
    await tap(h, find.text('اعتماد الترتيب'));
    await h.scrollTo(h.taskCard('114:1-6'));
    expect(h.store.settings.newOrder.kind, OrderKind.ammaFirst);
    h.expectClean('first run');
  });

  testWidgets('changing the order in the middle of a surah asks, and nothing is lost', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device(textScale: 1.3);
    await Walkthrough(h).fastForward(4);
    final started = h.store.allSets.where((s) => s.isStarted).length;
    await openOrder(h);
    await tap(h, find.text('جزء عمّ أولًا'));
    await tap(h, find.text('من النبأ'));
    expect(find.text('سورة النبأ'), findsOneWidget);
    expect(find.text('سورة البقرة، الآية ١٨'), findsOneWidget, reason: 'where it goes on afterwards');

    await tap(h, find.text('اعتماد الترتيب'));
    expect(find.text('هل تُتمّ سورة البقرة أولًا؟'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5)); // closing the question changes nothing
    await h.settle();
    expect(h.store.settings.newOrder, MemorizationOrder.mushaf);

    await tap(h, find.text('اعتماد الترتيب'));
    await tap(h, find.text('أُتمّها أولًا'));
    expect(h.store.settings.newOrder.finishFirst, 2);
    expect(h.store.todayPlan.newTasks.single.id, '2:18-25');
    expect(find.textContaining('تُتمّ البقرة، ثم جزء عمّ أولًا'), findsOneWidget);

    await tap(h, find.text('ترتيب الحفظ'));
    await tap(h, find.text('سور أختارها وأرتّبها'));
    await tap(h, find.text('٣. آل عمران'));
    await tap(h, find.text('٤. النساء'));
    await tap(h, find.text('تم'));
    expect(find.text('سورة آل عمران'), findsOneWidget);
    await tap(h, find.text('اعتماد الترتيب'));
    await tap(h, find.text('أبدأ بالجديد الآن'));
    expect(h.store.todayPlan.newTasks.first.surahId, 3);
    expect(h.store.allSets.where((s) => s.isStarted).length, started);
    await h.relaunch();
    expect(h.store.settings.newOrder.surahs, [3, 4]);
    h.expectClean('order');
  });

  testWidgets('from a juz, and from an ayah', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device(textScale: 1.3);
    await Walkthrough(h).fastForward(1);
    await openOrder(h);
    await tap(h, find.text('من موضع أختاره'));
    await tap(h, find.text('أو من أول جزء'));
    await tap(h, find.text('الجزء ٢: البقرة ١٤٢').last);
    expect(find.text('سورة البقرة، الآية ١٤٢'), findsOneWidget);
    await tap(h, find.text('اعتماد الترتيب'));
    expect(h.store.todayPlan.newTasks.first.startVerse, 142);
    h.expectClean('from a juz');
  });

  testWidgets('a surah finished: the station, review only, and back', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device(textScale: 1.3);
    AppHarness.freshInstall();
    await h.launch();
    await h.store.applyPriorKnowledge({1: 7, 2: 277});
    await h.settle();
    // Recorded by hand: the question comes after the session sheet, not over it.
    await h.recordTask('2:278-286');
    expect(find.text('ما شاء الله! أتممت سورة البقرة'), findsWidgets);
    await tap(h, find.text('أكتفي بالمراجعة مؤقتًا'));
    await tap(h, find.text('أوقف الحفظ الجديد'));
    expect(h.store.settings.newPaused, isTrue);
    expect(find.text('الحفظ الجديد متوقف مؤقتًا'), findsOneWidget);
    await h.relaunch();
    expect(find.text('أكتفي بالمراجعة مؤقتًا'), findsNothing, reason: 'asked once');
    await tap(h, find.text('استئناف الحفظ الجديد'));
    expect(h.store.settings.newPaused, isFalse);
    expect(find.text('الحفظ الجديد متوقف مؤقتًا'), findsNothing);
    h.expectClean('station');
  });

  testWidgets('closing the station goes on; the plan page stops and resumes', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device(textScale: 1.3);
    AppHarness.freshInstall();
    await h.launch();
    await h.store.applyPriorKnowledge({1: 7, 2: 277});
    await h.store.recordSession(
        surahId: 2, startVerse: 278, endVerse: 286, type: SessionType.newMemorization, quality: 0.9);
    await h.settle();
    expect(find.text('أبدأ من مكان آخر'), findsOneWidget);
    Navigator.of(tester.element(find.text('أبدأ من مكان آخر'))).pop();
    await h.settle();
    expect(find.text('أبدأ من مكان آخر'), findsNothing);
    expect(h.store.pendingStation, isNull);
    expect(h.store.settings.newPaused, isFalse);

    await h.openTab('الجدول');
    await tap(h, find.text('خطة الحفظ'));
    await tap(h, find.text('إيقاف الحفظ الجديد مؤقتًا'));
    await tap(h, find.text('أوقف الحفظ الجديد'));
    expect(h.store.settings.newPaused, isTrue);
    await tap(h, find.text('إيقاف الحفظ الجديد مؤقتًا'));
    expect(h.store.settings.newPaused, isFalse);
    await tap(h, find.text('أُكمل مباشرة'));
    expect(h.store.settings.askAfterSurah, isFalse);
    h.expectClean('plan page');
  });
}
