import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/screens/main_screen.dart';
import 'package:kottab/widgets/home/today_focus.dart';
import 'package:kottab/widgets/schedule/settings_item.dart';
import 'package:kottab/widgets/sessions/add_session_modal.dart';
import 'package:kottab/widgets/surahs/surah_card.dart';

import '../support/app_harness.dart';
import '../support/walkthrough.dart';

/// The manual checklist items that do not need a phone: dark mode from the
/// drawer, the name dialog, reset with its confirmation, the algorithm
/// steppers, and search navigation — all through the real screens.
void main() {
  testWidgets('drawer: dark mode switch flips the theme and survives a relaunch', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).fastForward(2);
    Brightness brightness() => Theme.of(tester.element(find.byType(MainScreen))).brightness;
    expect(brightness(), Brightness.light);

    await h.openDrawer();
    await tester.tap(find.text('الوضع الداكن'));
    await h.settle();
    expect(brightness(), Brightness.dark);
    expect(h.store.settings.themeMode, ThemeMode.dark);

    await h.relaunch();
    expect(brightness(), Brightness.dark);
    for (final tab in ['السور', 'الإحصائيات', 'الجدول']) {
      await h.openTab(tab);
      await h.scrollToEnd();
      h.check('dark $tab');
    }
    h.expectClean('dark mode');
  });

  testWidgets('drawer header: the name dialog updates the greeting everywhere', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).fastForward(2, name: '');
    expect(find.text('مرحبًا بك'), findsOneWidget);

    await h.openDrawer();
    await tester.tap(find.text('مرحبًا بك في كتّاب'));
    await h.settle();
    await tester.enterText(find.byType(TextField), 'محمد');
    await tester.tap(find.text('حفظ'));
    await h.settle();
    expect(find.text('مرحبًا محمد'), findsOneWidget);
    await h.openDrawer();
    expect(find.descendant(of: find.byType(Drawer), matching: find.text('محمد')), findsOneWidget);
    expect(find.descendant(of: find.byType(Drawer), matching: find.text('م')), findsOneWidget, reason: 'avatar initial');
    h.expectClean('name');
  });

  testWidgets('data: reset asks for confirmation, then the app is like new', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).fastForward(3);
    expect(h.store.sessions.length, 3);

    await h.openDrawerItem('النسخ الاحتياطي');
    expect(find.textContaining('٣ جلسات'), findsOneWidget);
    // While the confirm dialog is open the tiles behind it show a spinner,
    // so pump fixed durations instead of settling.
    await tester.tap(find.text('إعادة تعيين البيانات').last);
    await h.pumpFor(const Duration(milliseconds: 400));
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('إلغاء'));
    await h.settle();
    expect(h.store.sessions.length, 3, reason: 'cancelling keeps everything');

    await tester.tap(find.text('إعادة تعيين البيانات').last);
    await h.pumpFor(const Duration(milliseconds: 400));
    await tester.tap(find.text('حذف كل شيء'));
    await h.settle();
    expect(find.text('تمت إعادة تعيين البيانات'), findsOneWidget);
    expect(h.store.sessions, isEmpty);
    expect(find.textContaining('٠ جلسات'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await h.settle();
    await h.scrollTo(find.byType(TodayFocus));
    expect(h.taskCards().map((c) => c.task.id), ['1:1-7'], reason: 'back to Al-Fatiha');
    expect(find.text('مرحبًا بك'), findsNothing, reason: 'hero is scrolled away; name is gone after relaunch');
    await h.relaunch();
    expect(find.text('مرحبًا بك'), findsOneWidget);
    expect(h.store.isFirstTime, isTrue);
    h.expectClean('reset');
  });

  testWidgets('schedule: the window stepper changes tomorrow\'s reviews on screen', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device(size: AppHarness.tallPhone);
    await Walkthrough(h).fastForward(5);
    await h.openTab('الجدول');
    // Day 5: the 20-ayah window holds the three Baqarah sets of the first
    // rubʿ as one task; Al-Fatiha waits for its 5-day cycle. A 30-ayah
    // window brings it back into daily review, today and tomorrow.
    expect(h.store.todayPlan.recentTasks.map((t) => t.id), ['2:1-25']);
    expect(h.store.weekPlan[1].recentTasks.map((t) => t.id), ['2:10-34']);
    await tester.tap(find.text('خطة الحفظ'));
    await h.settle();
    await h.scrollTo(find.text('حجم مجموعة المراجعة'));
    final plus = find.descendant(of: find.byType(SettingsItem).at(1), matching: find.byIcon(Icons.add));
    for (var i = 0; i < 10; i++) {
      await tester.tap(plus);
      await tester.pump();
    }
    await h.settle();
    expect(h.store.settings.reviewWindowVerses, 30);
    expect(find.text('٣٠'), findsOneWidget);
    expect(h.store.todayPlan.recentTasks.map((t) => t.id), ['1:1-7', '2:1-25']);
    expect(h.store.weekPlan[1].recentTasks.map((t) => t.id), ['2:1-34']);
    await tester.tap(find.byType(BackButton));
    await h.settle();
    await h.openTab('الرئيسية');
    expect(h.taskCards().where((c) => c.task.id == '1:1-7').single.task.lane.name, 'recentReview');

    await h.relaunch();
    expect(h.store.settings.reviewWindowVerses, 30);
    h.expectClean('window stepper');
  });

  testWidgets('search: a surah result opens the Surahs tab on that surah; a set result opens the modal',
      (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).fastForward(2);
    await tester.tap(find.byIcon(Icons.search));
    await h.settle();
    await tester.enterText(find.byType(TextField), 'يس');
    await h.settle();
    await tester.tap(find.text('سورة · اضغط لعرض المجموعات'));
    await h.settle();
    final expanded = tester.widgetList<SurahCard>(find.byType(SurahCard)).where((c) => c.isExpanded).single;
    expect(expanded.surah.id, 36);
    expect(find.text('الآيات ١-٩'), findsOneWidget, reason: 'the first set of Ya-Sin');

    await tester.tap(find.byIcon(Icons.search));
    await h.settle();
    await tester.enterText(find.byType(TextField), '١-٧');
    await h.settle();
    await tester.tap(find.descendant(of: find.byType(ListView), matching: find.text('الفاتحة ١-٧')));
    await h.settle();
    expect(find.byType(AddSessionModal), findsOneWidget);
    expect(find.text('مجموعة واحدة · ٧ آيات'), findsOneWidget);
    await tester.tap(find.text('إلغاء'));
    await h.settle();
    // Back on the search screen; leaving and returning shows both queries in the history.
    await tester.tap(find.byType(BackButton));
    await h.settle();
    await tester.tap(find.byIcon(Icons.search));
    await h.settle();
    // Search reopens on the last query; clearing it shows the history.
    expect(find.descendant(of: find.byType(ListView), matching: find.text('الفاتحة ١-٧')), findsOneWidget);
    await tester.tap(find.byIcon(Icons.clear));
    await h.settle();
    expect(find.text('عمليات البحث الأخيرة'), findsOneWidget);
    expect(find.descendant(of: find.byType(ListTile), matching: find.text('١-٧')), findsOneWidget);
    expect(find.descendant(of: find.byType(ListTile), matching: find.text('يس')), findsOneWidget);
    h.expectClean('search');
  });
}
