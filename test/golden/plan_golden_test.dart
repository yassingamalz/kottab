import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
  }
}
