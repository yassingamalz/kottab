import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/screens/main_screen.dart';
import 'package:kottab/screens/onboarding_screen.dart';
import 'package:kottab/screens/prior_knowledge/prior_knowledge_wizard.dart';

import '../support/app_harness.dart';
import '../support/walkthrough.dart';

/// Answers the wizard must not lose, the phone's Back button, and names
/// that must be readable in full.
void main() {
  Future<AppHarness> openWizard(WidgetTester tester, {double textScale = 1.0, Size size = const Size(360, 640)}) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device(size: size, textScale: textScale);
    await Walkthrough(h).install();
    PriorKnowledgeWizard.open(tester.element(find.byType(MainScreen)));
    await h.settle();
    return h;
  }

  Future<void> next(WidgetTester tester, AppHarness h) async {
    await tester.tap(find.text('متابعة'));
    await h.settle();
  }

  testWidgets('a partial surah without an amount is asked for, not dropped', (tester) async {
    final h = await openWizard(tester);
    await tester.tap(find.text('البقرة'));
    await tester.tap(find.text('آل عمران'));
    await h.settle();
    await next(tester, h);
    await tester.tap(find.text('تحويل لجزئي').first);
    await h.settle();
    await h.scrollTo(find.text('تحويل لجزئي'));
    await tester.tap(find.text('تحويل لجزئي'));
    await h.settle();
    await next(tester, h);

    await tester.enterText(find.byType(TextField).first, '20');
    await h.settle();
    expect(find.text('٢٠'), findsOneWidget, reason: 'shown in Arabic digits');
    await next(tester, h);
    expect(find.text('إلى أي آية تحفظ؟'), findsOneWidget, reason: 'Āl ʿImrān has no amount yet');
    expect(find.text('إزالة السورة من القائمة').hitTestable(), findsOneWidget, reason: 'and its card is in view');

    await tester.tap(find.text('إزالة السورة من القائمة'));
    await h.settle();
    await next(tester, h);
    expect(find.text('ملخص ما تحفظه'), findsOneWidget);
    expect(find.text('سورة واحدة'), findsOneWidget, reason: 'only what counts is counted');
    await tester.tap(find.text('تأكيد وبدء الخطة'));
    await h.settle();
    expect(h.store.priorKnowledge.knownUpTo, {2: 17});
    h.expectClean('partial amounts');
  });

  testWidgets('a surah of one set cannot be partial', (tester) async {
    final h = await openWizard(tester);
    await tester.tap(find.text('الفاتحة'));
    await h.settle();
    await next(tester, h);
    expect(find.text('الفاتحة'), findsOneWidget);
    expect(find.text('تحويل لجزئي'), findsNothing);
  });

  testWidgets('Back returns to the previous step with the answers kept', (tester) async {
    final h = await openWizard(tester);
    await tester.tap(find.text('البقرة'));
    await h.settle();
    await next(tester, h);
    await tester.tap(find.text('تحويل لجزئي'));
    await h.settle();
    await next(tester, h);
    await tester.enterText(find.byType(TextField), '100');
    await h.settle();
    await next(tester, h);
    expect(find.text('ملخص ما تحفظه'), findsOneWidget);

    for (final title in ['إلى أي آية تحفظ؟', 'أي هذه السور لا تحفظها كاملة؟', 'اختر السور التي تحفظها، كاملة أو جزئيًا']) {
      await tester.binding.handlePopRoute();
      await h.settle();
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('اخترت سورة واحدة'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await h.settle();
    expect(find.byType(PriorKnowledgeWizard), findsNothing);
    expect(h.store.priorKnowledge.isEmpty, isTrue, reason: 'nothing was confirmed');
  });

  testWidgets('Back in onboarding returns to the previous question', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device(textScale: 1.3);
    AppHarness.freshInstall();
    await h.launch(onboarding: true);
    await tester.tap(find.text('تخطي').first);
    await h.settle();
    await next(tester, h);
    await next(tester, h);
    expect(find.text('هل تحفظ شيئًا من القرآن؟'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await h.settle();
    expect(find.text('كيف تريد أن تحفظ؟'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await h.settle();
    expect(find.text('ما اسمك؟'), findsOneWidget);
    expect(find.byType(OnboardingScreen), findsOneWidget);
    h.expectClean('onboarding at 1.3×');
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('every surah name is written in full, $scale×', (tester) async {
      final h = await openWizard(tester, textScale: scale, size: const Size(360, 12000));
      await tester.tap(find.text('الكل'));
      await h.settle();
      await next(tester, h);
      final cut = <String>[];
      void checkNames() {
        for (final e in find.byType(RichText).evaluate()) {
          final p = e.renderObject! as RenderParagraph;
          final broken = p.getMinIntrinsicWidth(double.infinity) > p.size.width + 0.5;
          if (p.didExceedMaxLines || broken) cut.add(p.text.toPlainText());
        }
      }

      checkNames();
      expect(find.text('المجادلة'), findsOneWidget);
      // The same under «جزئيًا», where the cards are narrower.
      for (var i = 0; i < 12; i++) {
        await tester.tap(find.text('تحويل لجزئي').first);
        await h.settle();
      }
      checkNames();
      expect(cut, isEmpty);
      h.expectClean('names');
    });
  }

  testWidgets('the length of the first pass is the user\'s choice', (tester) async {
    final h = await openWizard(tester, size: const Size(360, 900));
    await tester.tap(find.text('الكل'));
    await h.settle();
    await next(tester, h);
    await next(tester, h);
    await tester.tap(find.text('٦٠ يومًا'));
    await h.settle();
    expect(find.textContaining('مراجعةً كل يوم'), findsOneWidget);
    await tester.tap(find.text('تأكيد وبدء الخطة'));
    await h.settle();
    expect(h.store.priorKnowledge.firstPassDays, 60);
    h.expectClean('first pass');
  });
}
