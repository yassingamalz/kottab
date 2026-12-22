// Small things a person runs into: search as they type it, a name taken back,
// small phones and the keyboard.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/screens/main_screen.dart';
import 'package:kottab/screens/prior_knowledge/prior_knowledge_wizard.dart';
import 'package:kottab/widgets/sessions/add_session_modal.dart';

import '../support/app_harness.dart';
import '../support/walkthrough.dart';

void main() {
  Future<AppHarness> app(WidgetTester tester, {Size size = const Size(360, 640), int day = 1}) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device(size: size);
    await Walkthrough(h).fastForward(day);
    return h;
  }

  Future<AppHarness> wizard(WidgetTester tester, {Size size = const Size(360, 900)}) async {
    final h = await app(tester, size: size);
    PriorKnowledgeWizard.open(tester.element(find.byType(MainScreen)));
    await h.settle();
    return h;
  }

  for (final (query, surah) in [
    ('٣٦', 'يس'),
    ('36', 'يس'),
    ('الاعراف', 'الأعراف'),
    ('الفاتحه', 'الفاتحة'),
    ('ال عمران', 'آل عمران'),
  ]) {
    testWidgets('the wizard finds $surah as «$query»', (tester) async {
      await wizard(tester);
      await tester.enterText(find.byType(TextField), query);
      await tester.pump();
      expect(find.text(surah), findsOneWidget);
    });
  }

  testWidgets('a reset also empties the search history', (tester) async {
    final h = await app(tester, day: 2);
    await tester.tap(find.byIcon(Icons.search));
    await h.settle();
    await tester.enterText(find.byType(TextField), 'يس');
    await h.settle();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await h.settle();
    await tester.tap(find.byIcon(Icons.clear));
    await h.settle();
    expect(find.widgetWithText(ListTile, 'يس'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await h.settle();
    await h.openDrawerItem('النسخ الاحتياطي');
    await h.scrollTo(find.text('إعادة تعيين البيانات').last);
    await tester.tap(find.text('إعادة تعيين البيانات').last);
    await h.pumpFor(const Duration(milliseconds: 400));
    await tester.tap(find.text('حذف كل شيء'));
    await h.settle();
    await h.dismissSnackBar();
    await tester.tap(find.byType(BackButton));
    await h.settle();
    await tester.tap(find.byIcon(Icons.search));
    await h.settle();
    expect(find.widgetWithText(ListTile, 'يس'), findsNothing);
  });

  testWidgets('onboarding: a name taken back is not kept', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    AppHarness.freshInstall();
    await h.launch(onboarding: true);
    await tester.tap(find.text('تخطي').first);
    await h.settle();
    await tester.enterText(find.byType(TextField), 'خطأ');
    await tester.tap(find.text('متابعة'));
    await h.settle();
    await tester.tap(find.byType(BackButton));
    await h.settle();
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text('متابعة'));
    await h.settle();
    expect(h.store.user.name, '');
  });

  testWidgets('onboarding: «تخطي» keeps the pace chosen on the page', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    AppHarness.freshInstall();
    await h.launch(onboarding: true);
    await tester.tap(find.text('تخطي').first);
    await h.settle();
    await tester.tap(find.text('متابعة'));
    await h.settle();
    await tester.tap(find.text('بأرباع الحزب'));
    await h.settle();
    await tester.tap(find.text('تخطي'));
    await h.settle();
    expect(find.byType(MainScreen), findsOneWidget);
    expect(h.store.settings.paceUnit, PaceUnit.rub);
  });

  testWidgets('settings: the number of known surahs is written correctly', (tester) async {
    final h = await app(tester);
    await h.store.applyPriorKnowledge({112: 4});
    await h.settle();
    await h.openDrawerItem('الإعدادات');
    expect(find.textContaining('سورة واحدة'), findsOneWidget);
    await h.store.applyPriorKnowledge({112: 4, 113: 5});
    await h.settle();
    expect(find.textContaining('سورتين'), findsOneWidget);
  });

  testWidgets('wizard: a number far too long means the whole surah', (tester) async {
    final h = await wizard(tester);
    await tester.tap(find.text('البقرة'));
    await h.settle();
    await tester.tap(find.text('متابعة'));
    await h.settle();
    await tester.ensureVisible(find.text('تحويل لجزئي'));
    await tester.tap(find.text('تحويل لجزئي'));
    await h.settle();
    await tester.tap(find.text('متابعة'));
    await h.settle();
    await tester.enterText(find.byType(TextField), '9' * 25);
    await h.settle();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '٢٨٦');
  });

  for (final (size, scale) in const [
    (Size(320, 568), 1.0),
    (Size(320, 568), 1.3),
    (Size(360, 640), 1.0),
    (Size(360, 640), 1.3),
  ]) {
    testWidgets('small phone ${size.width.toInt()}x${size.height.toInt()} at $scale×', (tester) async {
      final h = AppHarness(tester, start: Walkthrough.start)..device(size: size, textScale: scale);
      AppHarness.freshInstall();
      await h.launch(onboarding: true);
      for (var page = 1; page < 5 && find.text('التالي').evaluate().isNotEmpty; page++) {
        h.check('tutorial $page');
        await tester.tap(find.text('التالي'));
        await h.settle();
      }
      h.check('tutorial end');
      await tester.tap(find.text('ابدأ'));
      await h.settle();
      await tester.tap(find.text('متابعة'));
      await h.settle();
      h.check('pace, with the weekdays');
      await tester.tap(find.text('تخطي'));
      await h.settle();
      PriorKnowledgeWizard.open(tester.element(find.byType(MainScreen)));
      await h.settle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetViewInsets);
      await h.settle();
      h.check('wizard, keyboard open');
      await tester.enterText(find.byType(TextField), 'بق');
      await h.settle();
      h.check('wizard, searching');
      if (size.width == 360) {
        expect(find.text('البقرة').hitTestable(), findsOneWidget, reason: 'seen above the keyboard');
      }
      h.expectClean('small phone');
    });
  }

  testWidgets('split screen: the session sheet with the keyboard', (tester) async {
    final h = await app(tester, size: const Size(360, 320));
    await tester.tap(find.byType(FloatingActionButton));
    await h.settle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 170);
    addTearDown(tester.view.resetViewInsets);
    await h.settle();
    expect(find.byType(AddSessionModal), findsOneWidget);
    h.expectClean('sheet');
  });
}
