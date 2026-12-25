import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/config/app_theme.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/services/memorization_rules.dart';
import 'package:kottab/widgets/surahs/verse_set_card.dart';

/// A set still being memorized that already left the window (reviewed as an
/// old one) has the longest card: reviews, last session, next review.
void main() {
  testWidgets('the whole detail is readable on a small phone at 1.3×', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var set = QuranData.findSet('2:1-9')!;
    for (final (day, old) in [(22, false), (23, false), (24, true)]) {
      set = MemorizationRules.applySession(set,
          at: DateTime(2026, 12, day, 16), quality: .9, asOldReview: old, oldReviewCycleDays: 5);
    }
    expect(set.isMemorized, isFalse);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: MediaQuery(
        data: const MediaQueryData(size: Size(360, 640), textScaler: TextScaler.linear(1.3)),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 29),
              child: Align(
                alignment: Alignment.topCenter,
                child: VerseSetCard(
                    verseSet: set, reviewsToGraduate: 3, now: DateTime(2026, 12, 25), onTap: () {}),
              ),
            ),
          ),
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('آخر جلسة: أمس'), findsOneWidget);
    expect(find.textContaining('المراجعة القادمة: '), findsOneWidget);
    for (final e in find.byType(RichText).evaluate()) {
      final text = e.renderObject! as RenderParagraph;
      expect(text.didExceedMaxLines, isFalse, reason: text.text.toPlainText());
    }
  });
}
