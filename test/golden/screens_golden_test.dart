import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/models/mistake.dart';
import 'package:kottab/widgets/sessions/add_session_modal.dart';

import '../support/app_harness.dart';
import '../support/golden.dart';
import '../support/mistakes.dart';
import '../support/walkthrough.dart';

/// Every screen of the app in a representative state, at the phone size
/// (360×640) in both themes, plus the four tabs as full pages at the largest
/// font scale the app allows (1.3×). The state is the morning of day 4 of
/// the walkthrough: a new set, two recent reviews, three days of history.
///
/// Notes for reviewing diffs: the notifications screen shows its
/// "unavailable on this device" banner because there is no notification
/// plugin under `flutter test`; on a phone that banner is absent.
void main() {
  Future<void> back(WidgetTester tester, AppHarness h) async {
    await tester.tap(find.byType(BackButton).first);
    await h.settle();
  }

  Future<void> expandBaqarah(WidgetTester tester, AppHarness h) async {
    await tester.tap(find.text('البقرة').first);
    await h.settle();
  }

  for (final dark in [false, true]) {
    final suffix = dark ? '_dark' : '';
    final theme = dark ? ThemeMode.dark : ThemeMode.light;

    testWidgets('main tabs${dark ? ' (dark)' : ''}', (tester) async {
      final h = AppHarness(tester, start: Walkthrough.start)..device();
      await Walkthrough(h).fastForward(4);
      await h.store.updateSettings((s) => s.copyWith(themeMode: theme));
      await h.relaunch();
      await h.golden('screens/home$suffix');
      await h.openTab('السور');
      await expandBaqarah(tester, h);
      await h.golden('screens/surahs$suffix');
      await h.openTab('الإحصائيات');
      await h.golden('screens/stats$suffix');
      await h.openTab('الجدول');
      await h.golden('screens/schedule$suffix');
      h.expectClean('main tabs$suffix');
    }, tags: ['golden']);

    testWidgets('session modal and drawer${dark ? ' (dark)' : ''}', (tester) async {
      final h = AppHarness(tester, start: Walkthrough.start)..device();
      await Walkthrough(h).fastForward(4);
      await h.store.updateSettings((s) => s.copyWith(themeMode: theme));
      await h.relaunch();

      // Modal pre-filled from the two-set recent-review task, top and bottom halves.
      final card = h.taskCard('2:1-17');
      await h.scrollTo(card);
      await tester.tap(card);
      await h.settle();
      await h.golden('screens/session_modal$suffix');
      final sheetList = find.descendant(of: find.byType(AddSessionModal), matching: find.byType(Scrollable)).first;
      await tester.drag(sheetList, const Offset(0, -600));
      await h.settle();
      await h.golden('screens/session_modal_bottom$suffix');
      await tester.tap(find.text('إلغاء'));
      await h.settle();

      await h.openDrawer();
      await h.golden('screens/drawer$suffix');
      h.expectClean('modal and drawer$suffix');
    }, tags: ['golden']);
  }

  testWidgets('main tabs, full page at 1.3× text', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device(textScale: 1.3);
    await Walkthrough(h).fastForward(4);
    await h.goldenFullPage('screens/home_full_1.3x');
    await h.openTab('السور');
    await expandBaqarah(tester, h);
    await h.goldenFullPage('screens/surahs_full_1.3x', maxHeight: 1600);
    await h.openTab('الإحصائيات');
    await h.goldenFullPage('screens/stats_full_1.3x');
    await h.openTab('الجدول');
    await h.goldenFullPage('screens/schedule_full_1.3x');
    h.expectClean('full pages');
  }, tags: ['golden']);

  for (final (suffix, scale, theme) in [('', 1.0, ThemeMode.light), ('_1.3x', 1.3, ThemeMode.light), ('_dark', 1.0, ThemeMode.dark)]) {
    testWidgets('recitation mistakes$suffix', (tester) async {
      final h = AppHarness(tester, start: Walkthrough.start)..device(textScale: scale);
      await Walkthrough(h).install();
      const letter = MistakeSpot(1, 7, 3, 5);
      await h.store.markMistake(letter, MistakeKind.damma);
      await h.store.markMistake(letter, MistakeKind.sifa);
      await h.store.markMistake(const MistakeSpot(1, 5, 3), MistakeKind.hesitated);
      h.nextDay();
      await h.store.answerMistake(h.store.mistakes.last, false);
      await h.store.markMistake(letter, MistakeKind.sifa);
      await h.store.markMistake(MistakeSpot.part(1, (6, 1), (6, 3)), MistakeKind.forgot);
      await h.store.markMistake(const MistakeSpot(1, 7, 6), MistakeKind.replaced, note: 'الضالين');
      await h.launch(theme: theme);
      await h.golden('screens/mistakes_home$suffix');
      await h.tapText('السور');
      await h.tapText('الفاتحة');
      await h.tapText('الآيات ١-٧');
      await h.golden('screens/mistakes_session$suffix');
      await h.openAyat();
      await h.golden('screens/mistakes_ayat$suffix');
      await h.tapWord(7, 6);
      await h.golden('screens/mistakes_word$suffix');
      await h.tapText('تم');
      await h.tapWord(7, 3);
      await h.tapLetter(5);
      await h.golden('screens/mistakes_letter$suffix');
      await h.tapText('تم');
      await h.tapText('إنهاء');
      await h.golden('screens/mistakes_earlier$suffix');
      await tester.tap(find.byType(BackButton));
      await h.settle();
      await h.tapText('أخفِ النص');
      await h.tapWord(2, 1);
      await h.golden('screens/mistakes_covered$suffix');
      await h.relaunch();
      await h.openTab('الإحصائيات');
      await h.scrollTo(find.text('مواضع الضعف'));
      await h.golden('screens/mistakes_stats$suffix');
      await h.tapText('مواضع الضعف');
      await h.golden('screens/mistakes_weak_spots$suffix');
      h.expectClean('mistakes$suffix');
    }, tags: ['golden']);
  }

  testWidgets('home once the day is complete', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    final w = Walkthrough(h);
    await w.fastForward(4);
    await w.completeDay(4);
    await h.scrollTo(find.text('مهام الغد'));
    await h.golden('screens/home_done');
    h.expectClean('home done');
  }, tags: ['golden']);

  testWidgets('onboarding', (tester) async {
    deterministicCursors();
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    AppHarness.freshInstall();
    await h.launch(onboarding: true);
    await h.golden('screens/onboarding_tutorial');
    await tester.tap(find.text('تخطي').first);
    await h.settle();
    await h.golden('screens/onboarding_name');
    await tester.tap(find.text('متابعة'));
    await h.settle();
    await h.golden('screens/onboarding_pace');
    await tester.tap(find.text('بأرباع الحزب'));
    await h.settle();
    await h.golden('screens/onboarding_pace_hizb');
    await tester.tap(find.text('متابعة'));
    await h.settle();
    await h.golden('screens/onboarding_prior');
    h.expectClean('onboarding');
  }, tags: ['golden']);

  testWidgets('prior-knowledge wizard', (tester) async {
    deterministicCursors();
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).install();
    await h.openDrawerItem('الإعدادات');
    await tester.tap(find.text('ما أحفظه بالفعل'));
    await h.settle();
    await tester.tap(find.text('الفاتحة'));
    await tester.tap(find.text('البقرة'));
    await tester.tap(find.text('جزء عمّ'));
    await h.settle();
    await h.golden('screens/prior_wizard_pick');
    await tester.tap(find.text('متابعة'));
    await h.settle();
    await tester.tap(find.text('تحويل لجزئي').first);
    await h.settle();
    await h.golden('screens/prior_wizard_partial');
    await tester.tap(find.text('متابعة'));
    await h.settle();
    await tester.enterText(find.byType(TextField).first, '205');
    await h.settle();
    await h.golden('screens/prior_wizard_amounts');
    await tester.tap(find.text('متابعة'));
    await h.settle();
    await h.golden('screens/prior_wizard_summary');
    h.expectClean('prior wizard');
  }, tags: ['golden']);

  testWidgets('settings screens', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).fastForward(4);
    await h.openDrawerItem('الإعدادات');
    await h.golden('screens/settings');
    await tester.tap(find.text('المظهر'));
    await h.settle();
    await h.golden('screens/settings_appearance');
    await back(tester, h);
    await tester.tap(find.text('الإشعارات'));
    await h.settle();
    await h.golden('screens/settings_notifications');
    await back(tester, h);
    await tester.tap(find.text('البيانات والنسخ الاحتياطي'));
    await h.settle();
    await h.golden('screens/settings_data');
    h.expectClean('settings');
  }, tags: ['golden']);

  testWidgets('achievements, history, week detail', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).fastForward(4);
    await h.openDrawerItem('الإنجازات');
    await h.golden('screens/achievements');
    await back(tester, h);
    await h.openDrawerItem('سجل النشاط');
    await h.golden('screens/activity_detail');
    await back(tester, h);
    await h.scrollTo(find.text('تقدم الأسبوع'));
    await tester.tap(find.text('مشاهدة الكل').first); // weekly progress
    await h.settle();
    await h.golden('screens/weekly_detail');
    h.expectClean('secondary screens');
  }, tags: ['golden']);

  testWidgets('search', (tester) async {
    deterministicCursors();
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).fastForward(4);
    await tester.tap(find.byIcon(Icons.search));
    await h.settle();
    await h.golden('screens/search_empty');
    await tester.enterText(find.byType(TextField), 'البقرة');
    await h.settle();
    await h.golden('screens/search_results');
    h.expectClean('search');
  }, tags: ['golden']);

  testWidgets('help, faq, about', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).fastForward(4);
    await h.openDrawerItem('مساعدة ودعم');
    await h.golden('screens/help');
    await tester.tap(find.text('الأسئلة الشائعة'));
    await h.settle();
    await h.golden('screens/faq');
    await back(tester, h);
    await back(tester, h);
    await h.openDrawerItem('عن التطبيق');
    await h.golden('screens/about');
    h.expectClean('help');
  }, tags: ['golden']);
}
