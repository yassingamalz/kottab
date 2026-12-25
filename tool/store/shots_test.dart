import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/models/mistake.dart';
import 'package:kottab/models/session_type.dart';
import '../../test/support/app_harness.dart';
import '../../test/support/fonts.dart';
import '../../test/support/mistakes.dart';
import 'demo.dart';

/// Draws the real screens for the store images (demo data only) into
/// `build/store/`. Not under `test/`, so CI does not run it. See README.md.
Future<void> shot(AppHarness h, String name) async {
  final t = h.tester;
  await loadPictures(h);
  h.check(name);
  final layer = t.binding.renderViews.single.debugLayer! as OffsetLayer;
  await t.runAsync(() async {
    final image = await layer.toImage(Offset.zero & t.view.physicalSize, pixelRatio: 3);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('build/store/$name.png')..createSync(recursive: true)..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void shoot(String name, Future<void> Function(WidgetTester) body) => testWidgets(name, (tester) async {
      debugDisableShadows = false;
      try {
        await body(tester);
      } finally {
        debugDisableShadows = true;
      }
    });

void main() {
  setUpAll(loadAppFonts);
  shoot('home, plan, stats', (tester) async {
    final h = await demo(tester);
    final first = h.store.todayPlan.allTasks.first;
    await h.store.recordSession(surahId: first.surahId, startVerse: first.startVerse, endVerse: first.endVerse, type: first.lane, quality: .9);
    await shot(h, 'home');
    await h.openTab('الجدول');
    await shot(h, 'schedule');
    await h.tapText('خطة الحفظ');
    await shot(h, 'plan');
    await h.tapText('ترتيب الحفظ');
    await h.tapText('جزء عمّ أولًا');
    await shot(h, 'order');
    await h.launch();
    await h.openTab('الإحصائيات');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -330));
    await shot(h, 'stats');
    h.expectClean('light');
  });
  shoot('dark', (tester) async {
    final h = await demo(tester, theme: ThemeMode.dark);
    final first = h.store.todayPlan.allTasks.first;
    await h.store.recordSession(surahId: first.surahId, startVerse: first.startVerse, endVerse: first.endVerse, type: first.lane, quality: .9);
    await shot(h, 'dark');
    h.expectClean('dark');
  });
  shoot('station', (tester) async {
    final h = await demo(tester, days: 0);
    await h.store.applyPriorKnowledge({1: 7, 2: 277});
    await h.store.recordSession(surahId: 2, startVerse: 278, endVerse: 286, type: SessionType.newMemorization, quality: .9);
    await shot(h, 'station');
    h.expectClean('station');
  });
  shoot('mistakes', (tester) async {
    final h = await demo(tester, days: 3);
    const letter = MistakeSpot(1, 7, 3, 5);
    await h.store.markMistake(letter, MistakeKind.sifa);
    await h.store.markMistake(const MistakeSpot(1, 5, 3), MistakeKind.hesitated);
    await h.store.markMistake(MistakeSpot.part(1, (6, 1), (6, 3)), MistakeKind.forgot);
    await h.launch();
    await h.tapText('السور');
    await h.tapText('الفاتحة');
    await h.tapText('الآيات ١-٧');
    await h.openAyat();
    await shot(h, 'mistakes');
    await h.tapWord(7, 3);
    await h.tapLetter(5);
    await shot(h, 'mistake_letter');
    h.expectClean('mistakes');
  });
}
