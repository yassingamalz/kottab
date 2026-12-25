import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/models/prior_knowledge.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/screens/main_screen.dart';
import 'package:kottab/screens/prior_knowledge/prior_knowledge_wizard.dart';

import '../support/app_harness.dart';
import '../support/walkthrough.dart';

/// The "what do you already memorize?" feature through the real screens:
/// the onboarding question, the four-step wizard, the day-one plan, the
/// popup on reaching a partially known surah, and the settings entry.
void main() {
  /// Onboarding up to the prior-knowledge question.
  Future<void> reachQuestion(WidgetTester tester, AppHarness h) async {
    AppHarness.freshInstall();
    h.now = Walkthrough.start;
    await h.launch(onboarding: true);
    await tester.tap(find.text('تخطي').first); // tutorial
    await h.settle();
    await tester.tap(find.text('متابعة')); // name → pace
    await h.settle();
    await tester.tap(find.text('متابعة')); // pace → question
    await h.settle();
    expect(find.text('هل تحفظ شيئًا من القرآن؟'), findsOneWidget);
  }

  testWidgets('«لا» keeps the app as it was: Al-Fatiha is the first task', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await reachQuestion(tester, h);
    await tester.tap(find.text('لا، أبدأ من الفاتحة'));
    await h.settle();
    expect(find.byType(MainScreen), findsOneWidget);
    expect(h.store.priorKnowledge.isEmpty, isTrue);
    expect(h.store.todayPlan.newTasks.single.id, '1:1-7');
    h.expectClean('no prior knowledge');
  });

  testWidgets('«نعم»: Al-Fatiha whole, Al-Baqarah up to 205 → start at 203, seeds reviewed on day one', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await reachQuestion(tester, h);
    await tester.tap(find.text('نعم، أحفظ بعض السور'));
    await h.settle();
    expect(find.byType(PriorKnowledgeWizard), findsOneWidget);

    // Step 1: pick.
    await tester.tap(find.text('الفاتحة'));
    await tester.tap(find.text('البقرة'));
    await h.settle();
    expect(find.text('اخترت سورتين'), findsOneWidget);
    await tester.tap(find.text('متابعة'));
    await h.settle();

    // Step 2: Al-Baqarah is partial (the move button is the drag-and-drop alternative).
    expect(find.text('أي هذه السور لا تحفظها كاملة؟'), findsOneWidget);
    await tester.tap(find.text('تحويل لجزئي').first);
    await h.settle();
    expect(find.text('إرجاع لكاملة'), findsOneWidget, reason: 'Al-Baqarah sits under «جزئيًا»');
    await tester.tap(find.text('متابعة'));
    await h.settle();

    // Step 3: up to ayah 205 → snapped down to the set boundary 202.
    expect(find.text('إلى أي آية تحفظ؟'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '205');
    await h.settle();
    expect(find.textContaining('حتى الآية ٢٠٢'), findsOneWidget);
    await tester.tap(find.text('متابعة'));
    await h.settle();

    // Step 4: summary, then confirm.
    expect(find.text('٢٠٩'), findsOneWidget, reason: '7 + 202 ayat');
    expect(find.text('البقرة ٢٠٣'), findsOneWidget);
    await tester.tap(find.text('تأكيد وبدء الخطة'));
    await h.settle();

    expect(find.byType(MainScreen), findsOneWidget);
    final store = h.store;
    expect(store.priorKnowledge.knownUpTo, {1: 7, 2: 202});
    expect(store.statistics.memorizedVerses, 209);
    expect(store.todayPlan.newTasks.single.id, '2:203-210');
    expect(store.todayPlan.recentTasks.map((t) => t.id), ['2:183-202'], reason: 'the 20-ayah seed as one task');
    expect(store.todayPlan.oldTasks, isEmpty);
    await h.scrollTo(h.taskCard('2:203-210'));
    expect(find.textContaining('البقرة ٢٠٣-٢١٠'), findsWidgets);
    expect(find.textContaining('البقرة ١٨٣-٢٠٢'), findsWidgets);
    expect(store.pendingReachPrompt, isNull);

    // Day one on the phone: the seed is one recent review, the new set continues.
    final seed = await h.recordTask('2:183-202');
    expect(seed.session.type, SessionType.recentReview);
    expect(seed.session.setIds, ['2:183-188', '2:189-195', '2:196-202']);
    expect(store.setById('2:196-202').nextReviewAt, isNull, reason: 'window material: no SM-2 advance');
    await h.recordTask('2:203-210');
    expect(store.todayPlan.isComplete, isTrue);

    // The surahs tab shows the known material as memorized.
    await h.openTab('السور');
    expect(find.text('١٠٠٪'), findsOneWidget, reason: 'Al-Fatiha ring');
    h.expectClean('prior knowledge flow');

    // Everything survives a relaunch.
    await h.relaunch();
    expect(h.store.priorKnowledge.knownUpTo, {1: 7, 2: 202});
    expect(h.store.setById('1:1-7').priorKnowledge, isTrue);
  });

  testWidgets('reaching Āl ʿImrān asks once; «راجع أولًا» queues the known part and pauses new material', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).install();
    await h.store.applyPriorKnowledge({1: 7, 2: 280, 3: 51});
    await h.settle();
    expect(find.byType(AlertDialog), findsNothing, reason: 'the starting surah is never asked about');
    await h.recordTask('2:278-286');
    // Al-Baqarah is finished: its station comes first (docs/08 § 8.14).
    await tester.tap(find.text('أُكمل الحفظ'));
    await h.settle();

    h.nextDay();
    await h.resume();
    expect(find.text('وصلت إلى سورة آل عمران'), findsOneWidget);
    expect(find.textContaining('٥١ آية'), findsOneWidget);
    expect(find.textContaining('٢٠ آية يوميًا'), findsOneWidget, reason: 'the review group size');
    await tester.tap(find.text('راجع ما أحفظه أولًا'));
    await h.settle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(h.store.priorKnowledge.reachDecisions[3], ReachDecision.repeatFirst);
    expect(h.store.todayPlan.newTasks, isEmpty);
    expect(h.store.todayPlan.recentTasks.map((t) => t.id), contains('3:1-23'));
    await h.scrollTo(h.taskCard('3:1-23'));
    expect(find.textContaining('آل عمران ١-٢٣'), findsWidgets);

    // Not asked again after a relaunch or on the next day.
    await h.relaunch();
    expect(find.byType(AlertDialog), findsNothing);
    await h.recordTask('3:1-23');
    h.nextDay();
    await h.resume();
    expect(find.byType(AlertDialog), findsNothing);
    expect(h.store.todayPlan.recentTasks.map((t) => t.id), contains('3:24-51'));
    h.expectClean('reach prompt');
  });

  testWidgets('«تابع الحفظ الجديد» skips the repeat', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).install();
    await h.store.applyPriorKnowledge({1: 7, 2: 280, 3: 51});
    await h.settle();
    await h.recordTask('2:278-286');
    // Al-Baqarah is finished: its station comes first (docs/08 § 8.14).
    await tester.tap(find.text('أُكمل الحفظ'));
    await h.settle();
    h.nextDay();
    await h.resume();
    await tester.tap(find.text('تابع الحفظ الجديد'));
    await h.settle();
    expect(h.store.priorKnowledge.reachDecisions[3], ReachDecision.continueNew);
    expect(h.store.todayPlan.newTasks.single.id, '3:52-59');
    await h.scrollTo(h.taskCard('3:52-59'));
    expect(find.textContaining('آل عمران ٥٢-٥٩'), findsWidgets);
    h.expectClean('continue');
  });

  testWidgets('settings: the wizard reopens pre-filled and corrections apply', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).install();
    await h.store.applyPriorKnowledge({1: 7, 2: 202});
    await h.settle();
    await h.openDrawerItem('الإعدادات');
    expect(find.text('ما أحفظه بالفعل'), findsOneWidget);
    expect(find.textContaining('٢٠٩ آيات'), findsOneWidget);
    await tester.tap(find.text('ما أحفظه بالفعل'));
    await h.settle();
    expect(find.byType(PriorKnowledgeWizard), findsOneWidget);
    expect(find.text('اخترت سورتين'), findsOneWidget, reason: 'pre-filled');

    // Drop Al-Baqarah: only Al-Fatiha stays known.
    await tester.tap(find.text('البقرة'));
    await h.settle();
    await tester.tap(find.text('متابعة')); // pick → partial (Al-Fatiha whole)
    await h.settle();
    await tester.tap(find.text('متابعة')); // partial → summary
    await h.settle();
    expect(find.text('البقرة ١'), findsOneWidget);
    await tester.tap(find.text('تأكيد وبدء الخطة'));
    await h.settle();
    expect(find.text('تم تحديث ما تحفظه'), findsOneWidget);
    expect(h.store.priorKnowledge.knownUpTo, {1: 7});
    expect(h.store.setById('2:1-9').isStarted, isFalse);
    expect(h.store.statistics.memorizedVerses, 7);
    h.expectClean('settings wizard');
  });
}
