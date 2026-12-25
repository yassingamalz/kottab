import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/models/mistake.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/widgets/sessions/add_session_modal.dart';
import '../../test/support/app_harness.dart';
import '../../test/support/fonts.dart';
import '../../test/support/mistakes.dart';
import 'demo.dart';

/// Records the real screens in motion for the store video (demo data only),
/// one folder of frames and one `timeline.json` per scene, into
/// `build/store/video/`. Not under `test/`, so CI does not run it.
class Recorder {
  Recorder(this.h, this.scene);
  final AppHarness h;
  final String scene;
  bool rolling = false;
  int _shots = 0;
  final timeline = <Map<String, Object?>>[];

  Directory get dir => Directory('build/store/video/$scene');

  /// One frame of 1/30 s; an unchanged screen repeats the last picture.
  Future<void> _frame(Offset? touch) async {
    final moving = h.tester.binding.hasScheduledFrame;
    await h.tester.pump(const Duration(microseconds: 33333));
    if (!rolling) return;
    if (moving || _shots == 0) {
      final layer = h.tester.binding.renderViews.single.debugLayer! as OffsetLayer;
      await h.tester.runAsync(() async {
        final image = await layer.toImage(Offset.zero & h.tester.view.physicalSize, pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('${dir.path}/${_shots.toString().padLeft(4, '0')}.png').writeAsBytesSync(png!.buffer.asUint8List());
        image.dispose();
      });
      _shots++;
    }
    timeline.add({'shot': _shots - 1, if (touch != null) 'touch': [touch.dx, touch.dy]});
  }

  Future<void> hold(double seconds, {Offset? touch}) async {
    for (var i = 0; i < (seconds * 30).round(); i++) {
      await _frame(touch);
    }
  }

  Future<void> tapAt(Offset at, {double then = .7}) async {
    await hold(.3, touch: at);
    await h.tester.tapAt(at);
    await hold(.1, touch: at);
    await hold(then);
  }

  Future<void> tap(Finder finder, {double then = .7}) => tapAt(h.tester.getCenter(finder), then: then);

  Future<void> scrollBy(double pixels, {double seconds = .9}) async {
    final position = h.tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    unawaited(position.animateTo(position.pixels + pixels,
        duration: Duration(milliseconds: (seconds * 1000).round()), curve: Curves.easeInOutCubic));
    await hold(seconds + .1);
  }
}

void main() {
  setUpAll(loadAppFonts);

  /// Plays the scene twice: the first pass only loads the pictures.
  void scene(String name, Future<AppHarness> Function(WidgetTester) open, Future<void> Function(Recorder, WidgetTester) play) {
    testWidgets(name, (tester) async {
      debugDisableShadows = false;
      try {
        for (final rolling in [false, true]) {
          final h = await open(tester);
          final r = Recorder(h, name)..rolling = rolling;
          if (rolling) {
            if (r.dir.existsSync()) r.dir.deleteSync(recursive: true);
            r.dir.createSync(recursive: true);
          }
          if (!rolling) await loadPictures(h);
          await play(r, tester);
          await loadPictures(h);
          h.expectClean(name);
          if (rolling) File('${r.dir.path}/timeline.json').writeAsStringSync(jsonEncode(r.timeline));
          await tester.pumpWidget(const SizedBox.shrink());
          await h.settle();
        }
      } finally {
        debugDisableShadows = true;
      }
    });
  }

  Future<AppHarness> atPlan(WidgetTester tester) async {
    final h = await demo(tester);
    await h.openTab('الجدول');
    await h.tapText('خطة الحفظ');
    return h;
  }

  scene('home', demo, (r, tester) async {
    await r.hold(1.0);
    await r.tap(find.byWidgetPredicate((w) => w.runtimeType.toString() == 'TaskCard').first, then: 1.0);
    await r.tap(find.descendant(of: find.byType(AddSessionModal), matching: find.text('حفظ')), then: 2.4);
  });

  scene('plan', atPlan, (r, tester) async {
    await r.hold(.9);
    await r.tap(find.text('بأرباع الحزب'), then: 1.3);
    await r.tap(find.text('بعدد الآيات'), then: 1.5);
  });

  scene('order', (tester) async {
    final h = await atPlan(tester);
    await h.tapText('ترتيب الحفظ');
    return h;
  }, (r, tester) async {
    await r.hold(.6);
    await r.tap(find.text('البقرة ثم جزء عمّ'), then: 1.0);
    await r.tap(find.text('جزء عمّ أولًا'), then: 1.8);
  });

  scene('station', (tester) async {
    final h = await demo(tester, days: 0);
    await h.store.applyPriorKnowledge({1: 7, 2: 277});
    await h.settle();
    return h;
  }, (r, tester) async {
    await r.hold(.5);
    await r.h.store.recordSession(surahId: 2, startVerse: 278, endVerse: 286, type: SessionType.newMemorization, quality: .9);
    await r.hold(3.4);
  });

  scene('stats', (tester) async {
    final h = await demo(tester);
    await h.openTab('الإحصائيات');
    return h;
  }, (r, tester) async {
    await r.hold(1.0);
    await r.scrollBy(330);
    await r.hold(2.0);
  });

  scene('mistakes', (tester) async {
    final h = await demo(tester, days: 3);
    await h.store.markMistake(const MistakeSpot(1, 5, 3), MistakeKind.hesitated);
    await h.launch();
    await h.tapText('السور');
    await h.tapText('الفاتحة');
    await h.tapText('الآيات ١-٧');
    await h.openAyat();
    return h;
  }, (r, tester) async {
    await r.hold(.9);
    await r.tapAt(wordAt(r.h, 7, 3), then: .9);
    await r.tap(find.byKey(const ValueKey('letter 5')), then: .9);
    await r.tap(find.text('الصفة').last, then: .8);
    await r.tap(find.text('تم').last, then: 1.1);
  });

  scene('dark', (tester) async {
    final h = await demo(tester);
    return h;
  }, (r, tester) async {
    await r.hold(.6);
    await r.h.store.updateSettings((c) => c.copyWith(themeMode: ThemeMode.dark));
    await r.hold(2.4);
  });
}
