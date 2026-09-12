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
    expect(h.store.todayPlan.newTasks.single.set.id, '1:1-7');
    h.expectClean('no prior knowledge');
  });

  testWidgets('«نعم»: Al-Fatiha whole, Al-Baqarah up to 205 → start at 201, seeds reviewed on day one', (tester) async {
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
    await tester.tap(find.byTooltip('نقل إلى جزئيًا').at(1));
    await h.settle();
    expect(find.byTooltip('نقل إلى كاملة'), findsOneWidget, reason: 'Al-Baqarah sits under «جزئيًا»');
    await tester.tap(find.text('متابعة'));
    await h.settle();

    // Step 3: up to ayah 205 → snapped to 200.
    expect(find.text('إلى أي آية تحفظ؟'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '205');
    await h.settle();
    expect(find.textContaining('حتى الآية ٢٠٠'), findsOneWidget);
    await tester.tap(find.text('متابعة'));
    await h.settle();

    // Step 4: summary, then confirm.
    expect(find.text('٢٠٧'), findsOneWidget, reason: '7 + 200 ayat');
    expect(find.textContaining('سيبدأ الحفظ الجديد من: البقرة ٢٠١'), findsOneWidget);
    await tester.tap(find.text('تأكيد'));
    await h.settle();

    expect(find.byType(MainScreen), findsOneWidget);
    final store = h.store;
    expect(store.priorKnowledge.knownUpTo, {1: 7, 2: 200});
    expect(store.statistics.memorizedVerses, 207);
    expect(store.todayPlan.newTasks.single.set.id, '2:201-210');
    expect(store.todayPlan.recentTasks.map((t) => t.set.id), ['2:181-190', '2:191-200']);
    expect(store.todayPlan.oldTasks, isEmpty);
    await h.scrollTo(h.taskCard('2:201-210'));
    expect(find.textContaining('البقرة ٢٠١-٢١٠'), findsWidgets);
    expect(store.pendingReachPrompt, isNull);

    // Day one on the phone: the seeds are recent reviews, the new set continues.
    await h.recordTask('2:191-200');
    expect(store.sessions.last.type, SessionType.recentReview);
    expect(store.setById('2:191-200').nextReviewAt, isNull, reason: 'window material: no SM-2 advance');
    await h.recordTask('2:201-210');
    await h.recordTask('2:181-190');
    expect(store.todayPlan.isComplete, isTrue);

    // The surahs tab shows the known material as memorized.
    await h.openTab('السور');
    expect(find.text('١٠٠٪'), findsOneWidget, reason: 'Al-Fatiha ring');
    h.expectClean('prior knowledge flow');

    // Everything survives a relaunch.
    await h.relaunch();
    expect(h.store.priorKnowledge.knownUpTo, {1: 7, 2: 200});
    expect(h.store.setById('1:1-7').priorKnowledge, isTrue);
  });

  testWidgets('reaching Āl ʿImrān asks once; «راجع أولًا» queues the known part and pauses new material', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).install();
    await h.store.applyPriorKnowledge({1: 7, 2: 280, 3: 50});
    await h.settle();
    expect(find.byType(AlertDialog), findsNothing, reason: 'the starting surah is never asked about');
    await h.recordTask('2:281-286');

    h.nextDay();
    await h.resume();
    expect(find.text('وصلت إلى سورة آل عمران'), findsOneWidget);
    expect(find.textContaining('٥٠ آية'), findsOneWidget);
    await tester.tap(find.text('راجع ما أحفظه أولًا'));
    await h.settle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(h.store.priorKnowledge.reachDecisions[3], ReachDecision.repeatFirst);
    expect(h.store.todayPlan.newTasks, isEmpty);
    expect(h.store.todayPlan.recentTasks.map((t) => t.set.id), containsAll(['3:1-10', '3:11-20']));
    await h.scrollTo(h.taskCard('3:1-10'));
    expect(find.textContaining('آل عمران ١-١٠'), findsWidgets);

    // Not asked again after a relaunch or on the next day.
    await h.relaunch();
    expect(find.byType(AlertDialog), findsNothing);
    await h.recordTask('3:1-10');
    await h.recordTask('3:11-20');
    h.nextDay();
    await h.resume();
    expect(find.byType(AlertDialog), findsNothing);
    expect(h.store.todayPlan.recentTasks.map((t) => t.set.id), containsAll(['3:21-30', '3:31-40']));
    h.expectClean('reach prompt');
  });

  testWidgets('«تابع الحفظ الجديد» skips the repeat', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).install();
    await h.store.applyPriorKnowledge({1: 7, 2: 280, 3: 50});
    await h.settle();
    await h.recordTask('2:281-286');
    h.nextDay();
    await h.resume();
    await tester.tap(find.text('تابع الحفظ الجديد'));
    await h.settle();
    expect(h.store.priorKnowledge.reachDecisions[3], ReachDecision.continueNew);
    expect(h.store.todayPlan.newTasks.single.set.id, '3:51-60');
    await h.scrollTo(h.taskCard('3:51-60'));
    expect(find.textContaining('آل عمران ٥١-٦٠'), findsWidgets);
    h.expectClean('continue');
  });

  testWidgets('settings: the wizard reopens pre-filled and corrections apply', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).install();
    await h.store.applyPriorKnowledge({1: 7, 2: 200});
    await h.settle();
    await h.openDrawerItem('الإعدادات');
    expect(find.text('ما أحفظه بالفعل'), findsOneWidget);
    expect(find.textContaining('٢٠٧ آية'), findsOneWidget);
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
    expect(find.textContaining('سيبدأ الحفظ الجديد من: البقرة ١'), findsOneWidget);
    await tester.tap(find.text('تأكيد'));
    await h.settle();
    expect(find.text('تم تحديث ما تحفظه'), findsOneWidget);
    expect(h.store.priorKnowledge.knownUpTo, {1: 7});
    expect(h.store.setById('2:1-10').isStarted, isFalse);
    expect(h.store.statistics.memorizedVerses, 7);
    h.expectClean('settings wizard');
  });
}
