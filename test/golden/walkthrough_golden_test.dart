import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/golden.dart';
import '../support/walkthrough.dart';

/// The owner's phone screenshots, generated instead of taken: the home
/// screen every morning and every evening of the eight-day walkthrough,
/// full-page, at the phone's 1.25× system font size — plus the session
/// modal on the day the first purple (old-review) task appears.
///
/// Regenerate after an intended UI change with
/// `flutter test --update-goldens test/golden`, then review the diff.
void main() {
  testWidgets('home screen, morning and evening of days 1-8', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device(textScale: 1.25);
    final w = Walkthrough(h);
    await w.install(name: 'ياسين');

    for (var day = 1; day <= Walkthrough.days.length; day++) {
      await w.morning(day);
      await h.goldenFullPage('walkthrough/day${day}_morning');

      if (day == 8) {
        // Al-Fatiha is back as an old review: the modal suggests the purple lane.
        final old = h.taskCard('1:1-7');
        await h.scrollTo(old);
        await tester.tap(old);
        await h.settle();
        await h.golden('walkthrough/day8_modal_old_review');
        await tester.tap(find.text('إلغاء'));
        await h.settle();
      }

      await w.completeDay(day);
      await h.goldenFullPage('walkthrough/day${day}_evening');
    }
    h.expectClean('walkthrough goldens');
  }, tags: ['golden']);
}
