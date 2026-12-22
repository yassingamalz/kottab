import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/widgets/home/weekly_progress.dart';
import 'package:kottab/widgets/shared/circle_progress.dart';

import '../support/app_harness.dart';
import '../support/walkthrough.dart';

/// The + button floats over the end of the page. It may cover empty card,
/// never a day of the week: today's ring is the one next to it.
void main() {
  for (final (size, scale) in [
    (const Size(360, 640), 1.0),
    (const Size(360, 640), 1.25),
    (const Size(360, 640), 1.3),
    (const Size(360, 760), 1.0),
    (const Size(412, 915), 1.25),
  ]) {
    testWidgets('the + button never covers a day of the week, ${size.width}×${size.height} at $scale×', (tester) async {
      final h = AppHarness(tester, start: Walkthrough.start)..device(size: size, textScale: scale);
      await Walkthrough(h).fastForward(4);
      await h.scrollTo(find.byType(WeeklyProgress));
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -80));
      await h.settle();
      expect(find.byType(FloatingActionButton), findsNothing, reason: 'out of the way while scrolling down');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 40));
      await h.settle();
      final fab = tester.getRect(find.byType(FloatingActionButton));
      final days = find.descendant(of: find.byType(WeeklyProgress), matching: find.byType(CircleProgress));
      expect(days, findsNWidgets(7));
      for (var i = 0; i < 7; i++) {
        final day = tester.getRect(days.at(i));
        // Side by side, so that no scroll position brings them together.
        expect(day.left, greaterThanOrEqualTo(fab.right), reason: 'day $i $day, button $fab');
      }
    });
  }
}
