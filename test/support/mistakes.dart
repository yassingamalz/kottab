import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/screens/mistakes/recitation_screen.dart';
import 'package:kottab/widgets/mistakes/passage.dart';

import 'app_harness.dart';

/// Drives the ayat page the way a thumb does: taps land on the words where
/// they are drawn.
extension MistakesHarness on AppHarness {
  /// From the open session sheet to the ayat.
  Future<void> openAyat() async {
    final row = find.text('الآيات والأخطاء');
    await tester.ensureVisible(row);
    await settle();
    await tester.tap(row);
    await settle();
    expect(find.byType(RecitationScreen), findsOneWidget);
  }

  /// Taps word [word] of [ayah] (0: its number).
  Future<void> tapWord(int ayah, int word) async {
    final passage = find.byWidgetPredicate((w) => w is Passage && w.startVerse <= ayah && ayah <= w.endVerse);
    await tester.scrollUntilVisible(passage, 200, scrollable: find.byType(Scrollable).last);
    Offset at() =>
        tester.getTopLeft(passage) + tester.state<PassageState>(passage).rectOf(ayah, word).center;
    final bottom = tester.view.physicalSize.height / tester.view.devicePixelRatio - 110;
    if (at().dy > bottom) {
      await tester.drag(find.byType(Scrollable).last, Offset(0, bottom - at().dy - 40));
      await settle();
    }
    await tester.tapAt(at());
    await settle();
  }

  Future<void> tapText(String text) async {
    await tester.ensureVisible(find.text(text).last);
    await settle();
    await tester.tap(find.text(text).last);
    await settle();
  }

  Future<void> tapLetter(int number) async {
    await tester.tap(find.byKey(ValueKey('letter $number')));
    await settle();
  }
}
