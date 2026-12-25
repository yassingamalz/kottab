import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/config/app_icons.dart';
import 'package:kottab/models/mistake.dart';
import 'package:kottab/models/session_type.dart';

import '../support/app_harness.dart';
import '../support/mistakes.dart';
import '../support/walkthrough.dart';

double contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

/// Every label on the screen whose colour is too close to what is painted
/// behind it. The text colour is read from the widget and the background from
/// the picture (the most common colour along the edge of the label's box): Flutter's own
/// `textContrastGuideline` guesses both from the pixels, and for 12 px text
/// takes the blurred glyph edges for the text colour.
Future<List<String>> lowContrast(WidgetTester tester) async {
  final view = tester.binding.renderViews.single;
  final layer = view.debugLayer! as OffsetLayer;
  final size = view.size;
  late final ByteData pixels;
  late final int width;
  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & size);
    width = image.width;
    pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    image.dispose();
  });
  final scale = width / size.width;
  final low = <String>{};
  for (final element in find.byType(RichText).hitTestable().evaluate()) {
    final box = element.renderObject! as RenderParagraph;
    final rect = (box.localToGlobal(Offset.zero) & box.size).intersect(Offset.zero & size);
    final counts = <int, int>{};
    final (top, bottom) = ((rect.top * scale).ceil(), (rect.bottom * scale).floor() - 1);
    final (left, right) = ((rect.left * scale).ceil(), (rect.right * scale).floor() - 1);
    for (var y = top; y <= bottom; y++) {
      final edgeRow = y == top || y == bottom;
      for (var x = left; x <= right; x += edgeRow || x == right ? 1 : right - x) {
        final rgba = pixels.getUint32((y * width + x) * 4);
        counts[rgba] = (counts[rgba] ?? 0) + 1;
      }
    }
    if (counts.isEmpty) continue;
    final rgba = counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    final background = Color(0xFF000000 | (rgba >> 8));
    box.text.visitChildren((span) {
      final style = span.style ?? box.text.style;
      final text = span is TextSpan ? (span.text ?? '') : '';
      final color = style?.color;
      if (color == null || text.trim().isEmpty) return true;
      final icon = style!.fontFamily == 'MaterialIcons' || style.fontFamily == AppIcons.fontFamily;
      final ratio = contrast(Color.alphaBlend(color, background), background);
      if (ratio < (icon ? 3 : 4.5)) {
        final name = icon ? 'icon ${text.codeUnits.map((c) => c.toRadixString(16)).join()}' : '«$text»';
        low.add('$name ${ratio.toStringAsFixed(2)} at ${rect.topLeft}');
      }
      return true;
    });
  }
  return low.toList();
}

/// Text needs 4.5:1 and icons 3:1 (WCAG AA). The palette test covers the colours by name;
/// the screen tests check every label that is drawn.
void main() {
  const accents = {
    'primary': AppColors.primary,
    'amber': AppColors.amber,
    'secondary': AppColors.secondary,
    'tertiary': AppColors.tertiary,
    'blue': AppColors.blue,
    'purple': AppColors.purple,
    'danger': AppColors.danger,
  };

  for (final (name, k) in [('light', KottabColors.light), ('dark', KottabColors.dark)]) {
    test('palette, $name: accents and greys are readable on every surface', () {
      final low = <String>[];
      void check(String what, Color fg, Color bg) {
        final ratio = contrast(fg, bg);
        if (ratio < 4.5) low.add('$what: ${ratio.toStringAsFixed(2)}');
      }

      final surfaces = {'card': k.card, 'background': k.background, 'subtleFill': k.subtleFill};
      for (final s in surfaces.entries) {
        check('textSecondary on ${s.key}', k.textSecondary, s.value);
        check('textTertiary on ${s.key}', k.textTertiary, s.value);
        for (final a in accents.entries) {
          check('${a.key} on ${s.key}', k.ink(a.value), s.value);
          check('${a.key} on its tint over ${s.key}', k.ink(a.value), Color.alphaBlend(k.tint(a.value), s.value));
        }
      }
      for (final ground in [...AppColors.header, ...AppColors.headerDark]) {
        check('title on the emerald', AppColors.onHeader, ground);
        check('soft text on the emerald', AppColors.onHeaderSoft, ground);
      }
      for (final a in accents.entries) {
        check('white on ${a.key}', Colors.white, AppColors.fill(a.value));
      }
      expect(low, isEmpty);
    });
  }

  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('every label on every screen, ${theme.name}', (tester) async {
      final h = AppHarness(tester, start: Walkthrough.start)..device(size: const Size(360, 1600));
      await Walkthrough(h).fastForward(9);
      await h.launch(theme: theme);
      final low = <String>[];
      Future<void> check(String screen) async {
        await h.settle();
        low.addAll([for (final label in await lowContrast(tester)) '$screen: $label']);
      }

      await check('home');
      for (final tab in ['السور', 'الإحصائيات', 'الجدول']) {
        await h.openTab(tab);
        await check(tab);
      }
      await h.openDrawer();
      await check('drawer');
      await h.relaunch();
      for (final type in ['حفظ جديد', 'مراجعة قريبة', 'مراجعة بعيدة']) {
        await tester.tap(find.byType(FloatingActionButton));
        await h.settle();
        await tester.tap(find.text(type).last);
        await check('session sheet, $type');
        await h.relaunch();
      }
      for (final item in ['الإنجازات', 'سجل النشاط', 'مساعدة ودعم', 'عن التطبيق', 'الإعدادات']) {
        await h.openDrawerItem(item);
        await check(item);
        await h.relaunch();
      }
      for (final item in ['المظهر', 'الإشعارات', 'البيانات والنسخ الاحتياطي']) {
        await h.openDrawerItem('الإعدادات');
        await tester.tap(find.text(item));
        await check(item);
        await h.relaunch();
      }
      await h.openDrawerItem('الإعدادات');
      await tester.tap(find.text('ما أحفظه بالفعل'));
      await h.settle();
      await tester.tap(find.text('الفاتحة'));
      await tester.tap(find.text('البقرة'));
      await check('wizard, pick');
      await tester.tap(find.text('متابعة'));
      await h.settle();
      await tester.tap(find.text('تحويل لجزئي').last);
      await check('wizard, partial');
      await tester.tap(find.text('متابعة'));
      await check('wizard, amounts');
      await tester.tap(find.text('متابعة'));
      await check('wizard, summary');
      await h.relaunch();
      await tester.tap(find.text('مشاهدة الكل').first);
      await check('weekly detail');
      await h.relaunch();
      await h.openDrawerItem('مساعدة ودعم');
      await tester.tap(find.text('الأسئلة الشائعة'));
      await check('faq');
      await h.relaunch();
      await tester.tap(find.byIcon(Icons.search));
      await h.settle();
      await tester.enterText(find.byType(TextField), 'البقرة');
      await check('search');
      await h.relaunch();
      await h.openTab('السور');
      await tester.tap(find.text('البقرة').first);
      await check('surah details');
      const letter = MistakeSpot(1, 7, 3, 5);
      await h.store.markMistake(letter, MistakeKind.damma);
      await h.store.markMistake(const MistakeSpot(1, 5, 3), MistakeKind.hesitated);
      h.nextDay();
      await h.store.markMistake(letter, MistakeKind.damma);
      await h.store.markMistake(const MistakeSpot(1, 6, 1), MistakeKind.forgot);
      await h.relaunch();
      await h.openTab('السور');
      await h.tapText('الفاتحة');
      await h.tapText('الآيات ١-٧');
      await h.openAyat();
      await check('ayat');
      await h.tapWord(7, 3);
      await check('mistake sheet, word');
      await h.tapLetter(5);
      await h.tapText(MistakeGroup.tajweed.label);
      await check('mistake sheet, letter');
      await h.tapText('تم');
      await h.tapText('إنهاء');
      await check('earlier mistakes');
      await h.tapText('الباقي صحيح');
      await check('earlier mistakes, answered');
      await h.relaunch();
      await h.openTab('الإحصائيات');
      await h.tapText('مواضع الضعف');
      await check('weak spots');
      await h.tapText('الفاتحة، الآية ٧ · مرتين');
      await check('weak spot');
      expect(low, isEmpty, reason: low.join('\n'));
    });

    testWidgets('every label of the plan and the station, ${theme.name}', (tester) async {
      final h = AppHarness(tester, start: Walkthrough.start)..device(size: const Size(360, 1600));
      await h.launch(theme: theme);
      final low = <String>[];
      Future<void> check(String screen) async {
        await h.settle();
        low.addAll([for (final label in await lowContrast(tester)) '$screen: $label']);
      }

      Future<void> tap(String label) async {
        await h.settle();
        await tester.tap(find.text(label).first);
      }

      await h.store.applyPriorKnowledge({1: 7, 2: 277});
      await h.store.recordSession(
          surahId: 2, startVerse: 278, endVerse: 286, type: SessionType.newMemorization, quality: 0.9);
      await check('station');
      await tap('أكتفي بالمراجعة مؤقتًا');
      await check('what to review');
      await tap('أوقف الحفظ الجديد');
      await check('home, new material stopped');
      await h.openTab('الجدول');
      await tap('خطة الحفظ');
      await check('plan, stopped');
      await tap('إيقاف الحفظ الجديد مؤقتًا');
      await check('plan');
      await tap('ترتيب الحفظ');
      await check('order');
      await tap('جزء عمّ أولًا');
      await check('order, the thirtieth juz');
      await tap('سور أختارها وأرتّبها');
      await tap('٣. آل عمران');
      await check('order, surahs');
      for (var i = 0; i < 4; i++) {
        h.nextDay();
      }
      await h.relaunch();
      await check('home after days away');
      expect(low, isEmpty, reason: low.join('\n'));
    });

    testWidgets('every label of the first launch, ${theme.name}', (tester) async {
      final h = AppHarness(tester, start: Walkthrough.start)..device(size: const Size(360, 900));
      AppHarness.freshInstall();
      await h.launch(onboarding: true, theme: theme);
      final low = <String>[];
      for (final (screen, next) in [
        ('tutorial', 'تخطي'),
        ('name', 'متابعة'),
        ('pace', 'متابعة'),
        ('prior', 'لا، أبدأ من الفاتحة'),
        ('home, day one', null),
      ]) {
        await h.settle();
        low.addAll([for (final label in await lowContrast(tester)) '$screen: $label']);
        if (next != null) await tester.tap(find.text(next).first);
      }
      expect(low, isEmpty, reason: low.join('\n'));
    });
  }
}
