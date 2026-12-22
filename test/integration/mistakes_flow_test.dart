import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/mistake.dart';
import 'package:kottab/screens/mistakes/earlier_mistakes_screen.dart';
import 'package:kottab/screens/mistakes/recitation_screen.dart';
import 'package:kottab/widgets/mistakes/mistake_sheet.dart';
import 'package:kottab/widgets/sessions/add_session_modal.dart';

import '../support/app_harness.dart';
import '../support/mistakes.dart';
import '../support/walkthrough.dart';

/// Marking mistakes in the real app and following them over the days.
void main() {
  Future<AppHarness> start(WidgetTester tester, {double textScale = 1, Size size = AppHarness.phone}) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device(textScale: textScale, size: size);
    await Walkthrough(h).install();
    return h;
  }

  Future<void> openTask(AppHarness h, String task) async {
    await h.scrollTo(h.taskCard(task));
    await h.tester.tap(h.taskCard(task));
    await h.settle();
  }

  List<(MistakeSpot, String)> marks(AppHarness h) => [for (final m in h.store.mistakes) (m.spot, m.code)];

  testWidgets('a word takes two taps, a letter three and can have two mistakes', (tester) async {
    final h = await start(tester);
    await openTask(h, '1:1-7');
    await h.openAyat();
    expect(find.text('لا أخطاء اليوم'), findsOneWidget);

    await h.tapWord(5, 3);
    await h.tapText('تردد');
    expect(find.byType(MistakeSheet), findsNothing);
    expect(marks(h), [(const MistakeSpot(1, 5, 3), 'hesitated')]);
    expect(find.text('خطأ واحد اليوم'), findsOneWidget);

    await h.tapWord(7, 3);
    await h.tapLetter(5);
    await h.tapText('ضمّة بدل الفتحة');
    await h.tapText('الصفة');
    await h.tapText('تم');
    expect(marks(h).skip(1),
        [(const MistakeSpot(1, 7, 3, 5), 'damma'), (const MistakeSpot(1, 7, 3, 5), 'sifa')]);
    expect(find.text('٣ أخطاء اليوم'), findsOneWidget);

    // A second tap on the kind takes it back.
    await h.tapWord(5, 3);
    await h.tapText('تردد');
    await h.tapText('تم');
    expect(h.store.mistakes, hasLength(2));

    // Nothing earlier to ask about: back to the sheet, which counts them.
    await h.tapText('إنهاء');
    expect(find.byType(RecitationScreen), findsNothing);
    expect(find.text('خطآن اليوم'), findsOneWidget);
    await h.tapText('حفظ');
    expect(h.store.sessions.single.quality, 0.8);
    h.expectClean('marking');
  });

  testWidgets('a replaced word, a forgotten part, a whole ayah, free words', (tester) async {
    final h = await start(tester);
    await openTask(h, '1:1-7');
    await h.openAyat();

    await h.tapWord(7, 6);
    await h.tapText('كلمة بدل كلمة');
    await tester.enterText(find.byType(TextField).last, 'الضالين');
    await h.settle();
    await h.tapText('تم');
    expect(h.store.mistakes.single.note, 'الضالين');

    // The part may be named from its end; it runs over two ayat.
    await h.tapWord(6, 2);
    await h.tapText('نسيت جزءًا من هنا…');
    expect(find.text('المس آخر كلمة نسيتها'), findsOneWidget);
    await h.tapWord(5, 3);
    expect(marks(h).last, (MistakeSpot.part(1, (5, 3), (6, 2)), 'forgot'));
    // It can be taken back from any of its words.
    await h.tapWord(5, 4);
    await h.tapText('جزء منسي (٤ كلمات)');
    expect(h.store.mistakes, hasLength(1));
    await h.tapText('تم');

    // Choosing a part can be given up, with the button or by going back.
    await h.tapWord(5, 1);
    await h.tapText('نسيت جزءًا من هنا…');
    await h.tapText('إلغاء');
    await h.tapWord(5, 1);
    await h.tapText('نسيت جزءًا من هنا…');
    await tester.binding.handlePopRoute();
    await h.settle();
    expect(find.byType(RecitationScreen), findsOneWidget);
    expect(find.text('إنهاء'), findsOneWidget);
    expect(h.store.mistakes, hasLength(1));

    await h.tapWord(4, 0);
    await h.tapText('نسيان');
    expect(marks(h).last, (const MistakeSpot(1, 4), 'forgot'));

    await h.tapWord(2, 1);
    await tester.enterText(find.byType(TextField).last, 'بدأت من آية أخرى');
    await h.settle();
    await h.tapText('تم');
    expect((h.store.mistakes.last.code, h.store.mistakes.last.note), ('note', 'بدأت من آية أخرى'));
    // An emptied note is no mistake.
    await h.tapWord(2, 1);
    expect(find.text('بدأت من آية أخرى'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '');
    await h.settle();
    await h.tapText('تم');
    expect(h.store.mistakes, hasLength(2));
    h.expectClean('parts');
  });

  testWidgets('day after day: asked about, repeated, corrected, then gone', (tester) async {
    final h = await start(tester);
    await openTask(h, '1:1-7');
    await h.openAyat();
    await h.tapWord(7, 3);
    await h.tapText('نسيان');
    await h.tapWord(7, 6);
    await h.tapText('تردد');
    await h.tapText('إنهاء');
    await h.tapText('حفظ');

    // Day 2: killed and reopened. One again, one right.
    h.nextDay();
    await h.relaunch();
    await openTask(h, '1:1-7');
    expect(find.text('من قبل: خطآن'), findsOneWidget);
    await h.openAyat();
    expect(find.text('خطآن من المرات السابقة'), findsOneWidget);
    await h.tapWord(7, 3);
    await h.tapText('نسيان');
    await h.tapText('إنهاء');
    expect(find.byType(EarlierMistakesScreen), findsOneWidget);
    expect([for (final m in h.store.mistakes) m.state], [MistakeState.repeating, MistakeState.fresh],
        reason: 'marked again while reciting');
    await h.tapText('الباقي صحيح');
    expect([for (final m in h.store.mistakes) m.state], [MistakeState.repeating, MistakeState.improving]);
    await h.tapText('متابعة');
    expect(find.byType(AddSessionModal), findsOneWidget);
    await h.tapText('حفظ');

    // Days 3 and 4: all right. A day skipped in between changes nothing.
    for (var i = 0; i < 2; i++) {
      h
        ..nextDay()
        ..nextDay();
      await h.resume();
      await h.dismissSnackBar();
      await h.openTab('السور');
      if (find.text('الآيات ١-٧').evaluate().isEmpty) await h.tapText('الفاتحة');
      await tester.tap(find.text('الآيات ١-٧'));
      await h.settle();
      await h.openAyat();
      await h.tapText('إنهاء');
      await h.tapText('الباقي صحيح');
      await h.tapText('متابعة');
      await h.tapText('إلغاء');
    }
    expect([for (final m in h.store.mistakes) m.state], [MistakeState.improving, MistakeState.corrected]);

    // The overview: one still open, and it can be deleted.
    await h.openTab('الإحصائيات');
    await h.scrollTo(find.text('مواضع الضعف'));
    await h.tapText('مواضع الضعف');
    expect(find.text('لم تُصحَّح بعد'), findsOneWidget);
    await h.tapText('الفاتحة، الآية ٧ · مرتين');
    expect(find.text('حدث الخطأ'), findsNWidgets(2));
    await h.tapText('افتح الآيات');
    expect(find.byType(RecitationScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await h.settle();
    await h.tapText('الفاتحة، الآية ٧ · مرتين');
    await h.tapText('حذف');
    await h.tapText('حذف');
    expect(h.store.mistakes, hasLength(1));
    expect(find.text('لا أخطاء تنتظر التصحيح'), findsOneWidget);
    h.expectClean('days');
  });

  testWidgets('reciting alone: the text is covered and opens ayah by ayah', (tester) async {
    final h = await start(tester);
    await openTask(h, '1:1-7');
    await h.openAyat();
    await h.tapText('أخفِ النص');
    await h.tapWord(3, 1);
    expect(find.byType(MistakeSheet), findsNothing, reason: 'the first tap uncovers the ayah');
    await h.tapWord(3, 1);
    expect(find.byType(MistakeSheet), findsOneWidget);
    await h.tapText('تم');
    // Remembered for the next time.
    await h.relaunch();
    await openTask(h, '1:1-7');
    await h.openAyat();
    expect(find.text('أظهر النص'), findsOneWidget);
    h.expectClean('covered');
  });

  testWidgets('a session without opening the ayat says nothing about the mistakes', (tester) async {
    final h = await start(tester);
    await h.store.markMistake(const MistakeSpot(1, 7, 3), MistakeKind.forgot);
    await h.recordTask('1:1-7');
    h.nextDay();
    await h.resume();
    await h.recordTask('1:1-7');
    expect(h.store.mistakes.single.history, hasLength(1));
    // And one answer left open stays open.
    h.nextDay();
    await h.resume();
    await openTask(h, '1:1-7');
    await h.openAyat();
    await h.tapText('إنهاء');
    await h.tapText('متابعة');
    expect(h.store.mistakes.single.history, hasLength(1));
  });

  testWidgets('every page holds the longest ayah and word at 1.3×, in the dark too', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device(textScale: 1.3);
    await Walkthrough(h).install();
    // 2:282 is the longest ayah; the word of 11 letters is in 15:22.
    const long = MistakeSpot(2, 282, 100, 1);
    await h.store.markMistake(long, MistakeKind.damma, note: 'ملاحظة طويلة ' * 12);
    await h.store.markMistake(MistakeSpot.part(2, (282, 5), (282, 90)), MistakeKind.forgot);
    await h.store.markMistake(const MistakeSpot(15, 22, 11), MistakeKind.replaced, note: 'كلمة أخرى ' * 15);
    await h.store.markMistake(const MistakeSpot(2, 282), MistakeKind.note, note: 'نص حر ' * 30);
    h.nextDay();
    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      await h.launch(theme: theme);
      Future<void> open(int surah, int ayah) async {
        final range = QuranData.snapRange(surah, ayah, ayah);
        Navigator.of(tester.element(find.byType(Scaffold).first)).push<void>(MaterialPageRoute(
            builder: (_) => RecitationScreen(surahId: surah, startVerse: range.start, endVerse: range.end)));
        await h.settle();
      }

      await open(15, 22);
      await h.tapWord(22, 8);
      expect(find.byKey(const ValueKey('letter 11')), findsOneWidget);
      await h.tapLetter(11);
      h.check('eleven letters $theme');
      await h.relaunch();
      await open(2, 282);
      h.check('ayat $theme');
      await h.tapWord(282, 1);
      for (final group in MistakeGroup.values) {
        await h.tapText(group.label);
        h.check('sheet ${group.name}');
      }
      await h.tapText('تم');
      await h.tapText('إنهاء');
      await h.scrollToEnd(scrollable: find.byType(Scrollable).last);
      h.check('earlier $theme');
      await h.relaunch();
      await h.openTab('الإحصائيات');
      await h.scrollTo(find.text('مواضع الضعف'));
      await h.tapText('مواضع الضعف');
      h.check('weak spots $theme');
      await h.scrollToEnd();
      h.check('weak spots end $theme');
    }
    h.expectClean('large text');
  });

  testWidgets('the screen reader finds the words, their mistakes and the ayah numbers', (tester) async {
    final handle = tester.ensureSemantics();
    final h = await start(tester);
    await h.store.markMistake(const MistakeSpot(1, 4, 2), MistakeKind.forgot);
    await openTask(h, '1:1-7');
    await h.openAyat();
    expect(find.semantics.byLabel('يَوْمِ، خطأ واحد'), findsOne);
    expect(find.semantics.byLabel('الآية ٤'), findsOne);
    tester.semantics.performAction(find.semantics.byLabel('يَوْمِ، خطأ واحد'), SemanticsAction.tap);
    await h.settle();
    expect(find.byType(MistakeSheet), findsOneWidget);
    expect(find.semantics.byLabel('الياء'), findsOne);
    handle.dispose();
  });
}
