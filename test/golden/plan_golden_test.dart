import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kottab/models/session_type.dart';
import 'package:kottab/widgets/stats/stats_widgets.dart';

import '../support/app_harness.dart';
import '../support/golden.dart';
import '../support/walkthrough.dart';

/// The plan page and what it opens, at the phone size in both themes and at
/// the largest text (1.3×).
void main() {
  for (final (suffix, scale, theme) in [
    ('', 1.0, ThemeMode.light),
    ('_1.3x', 1.3, ThemeMode.light),
    ('_dark', 1.0, ThemeMode.dark),
  ]) {
    testWidgets('plan and order$suffix', (tester) async {
      final h = AppHarness(tester, start: Walkthrough.start)..device(textScale: scale);
      Future<void> tap(String text) async {
        await tester.tap(find.text(text).last);
        await h.settle();
      }

      await Walkthrough(h).fastForward(4);
      await h.launch(theme: theme);
      await h.openTab('الجدول');
      await tap('خطة الحفظ');
      await h.golden('screens/plan$suffix');
      await tap('ترتيب الحفظ');
      await tap('جزء عمّ أولًا');
      await h.golden('screens/order$suffix');
      await tap('اعتماد الترتيب');
      await h.golden('screens/order_question$suffix');
      await tester.tapAt(const Offset(5, 5));
      await h.settle();
      await h.scrollTo(find.text('سور أختارها وأرتّبها'));
      await tap('سور أختارها وأرتّبها');
      for (final surah in ['٤. النساء', '٣. آل عمران']) {
        await tap(surah);
      }
      await h.golden('screens/order_pick$suffix');
      await tap('تم');
      await h.scrollTo(find.text('أضف أو أزل سورًا'));
      await h.golden('screens/order_surahs$suffix');
      h.expectClean('plan$suffix');
    }, tags: ['golden']);

    testWidgets('station$suffix', (tester) async {
      final h = AppHarness(tester, start: Walkthrough.start)..device(textScale: scale);
      await h.launch(theme: theme);
      await h.store.applyPriorKnowledge({1: 7, 2: 277});
      await h.store.recordSession(
          surahId: 2, startVerse: 278, endVerse: 286, type: SessionType.newMemorization, quality: 0.9);
      await h.settle();
      await h.golden('screens/station$suffix');
      await tester.ensureVisible(find.text('أكتفي بالمراجعة مؤقتًا'));
      await h.settle();
      await tester.tap(find.text('أكتفي بالمراجعة مؤقتًا'));
      await h.golden('screens/station_review$suffix');
      await tester.tap(find.text('أوقف الحفظ الجديد'));
      await h.golden('screens/home_paused$suffix');
      h.expectClean('station$suffix');
    }, tags: ['golden']);

    testWidgets('forecast$suffix', (tester) async {
      final h = AppHarness(tester, start: Walkthrough.start)..device(textScale: scale);
      await Walkthrough(h).fastForward(9);
      for (var i = 0; i < 6; i++) {
        h.nextDay();
      }
      await h.launch(theme: theme);
      await h.scrollTo(find.text('أهلًا بعودتك! ابدأ بما تيسّر لك اليوم.'));
      await h.golden('screens/home_back$suffix');
      await h.openTab('السور');
      await tester.tap(find.text('البقرة').first);
      await h.golden('screens/surah_forecast$suffix');
      await h.openTab('الإحصائيات');
      final section = find.widgetWithText(StatsSection, 'متى أُتمّ الحفظ؟');
      await h.scrollTo(section);
      await tester.ensureVisible(section);
      await h.golden('screens/stats_forecast$suffix');
      h.expectClean('forecast$suffix');
    }, tags: ['golden']);
  }
}
