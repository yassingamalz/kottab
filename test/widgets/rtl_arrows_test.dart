import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/walkthrough.dart';

/// Which way an arrow points on screen: Material mirrors the glyphs marked
/// `matchTextDirection` in a right-to-left layout.
enum _Points { left, right }

_Points _direction(WidgetTester tester, Finder icon) {
  final data = tester.widget<Icon>(icon).icon!;
  final drawnRight = data == Icons.arrow_forward || data == Icons.chevron_right;
  final drawnLeft = data == Icons.arrow_back || data == Icons.chevron_left;
  assert(drawnRight || drawnLeft, 'not an arrow: $data');
  final mirrored = data.matchTextDirection && Directionality.of(tester.element(icon)) == TextDirection.rtl;
  return drawnRight != mirrored ? _Points.right : _Points.left;
}

Finder _arrows(Finder within) => find.descendant(
      of: within,
      matching: find.byWidgetPredicate((w) =>
          w is Icon &&
          [Icons.arrow_forward, Icons.arrow_back, Icons.chevron_left, Icons.chevron_right].contains(w.icon)),
    );

/// Right-to-left: forward («opens this», «متابعة») points left, back points
/// right.
void main() {
  void expectAll(WidgetTester tester, Finder within, _Points direction, {required int count, required String where}) {
    final icons = _arrows(within);
    expect(icons, findsNWidgets(count), reason: where);
    for (var i = 0; i < count; i++) {
      expect(_direction(tester, icons.at(i)), direction, reason: '$where, arrow $i');
    }
  }

  testWidgets('settings rows point left, back arrows point right', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).fastForward(2);
    await h.openDrawerItem('الإعدادات');
    expectAll(tester, find.byType(ListView), _Points.left, count: 6, where: 'settings');
    expectAll(tester, find.byType(AppBar), _Points.right, count: 1, where: 'settings back');

    await tester.tap(find.text('الإشعارات'));
    await h.settle();
    expectAll(tester, find.byType(ListView), _Points.left, count: 1, where: 'reminder time');
    await tester.tap(find.byType(BackButton));
    await h.settle();

    await tester.tap(find.text('البيانات والنسخ الاحتياطي'));
    await h.settle();
    expectAll(tester, find.byType(ListView), _Points.left, count: 3, where: 'data');
  });

  testWidgets('prior-knowledge wizard: back points right, «متابعة» points left', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).fastForward(2);
    await h.openDrawerItem('الإعدادات');
    await tester.tap(find.text('ما أحفظه بالفعل'));
    await h.settle();
    expectAll(tester, find.byType(AppBar), _Points.right, count: 1, where: 'wizard back');
    expectAll(tester, find.byType(FilledButton), _Points.left, count: 1, where: 'wizard continue');
  });
}
