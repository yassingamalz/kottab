import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';

/// Golden helpers. Images live next to the test that owns them
/// (`test/golden/goldens/<name>.png`); regenerate with
/// `flutter test --update-goldens test/golden`.
extension GoldenHarness on AppHarness {
  /// Captures the whole window (app bar, body, navigation bar, overlays).
  Future<void> golden(String name) async {
    await settle();
    await _decodeImages();
    check('golden $name');
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  }

  /// Pictures are decoded outside the test's fake clock: without this they
  /// would be missing from the image.
  Future<void> _decodeImages() async {
    final images = find.byType(Image, skipOffstage: false).evaluate().toList();
    await tester.runAsync(() => Future.wait([
          for (final e in images) precacheImage((e.widget as Image).image, e),
        ]));
    await settle();
  }

  /// Captures the current tab in full, like a full-page screenshot: the
  /// window is stretched to the list's laid-out content height (capped at
  /// [maxHeight]) so every section is on the image, then restored.
  Future<void> goldenFullPage(String name, {double maxHeight = 6000}) async {
    await scrollToTop();
    final size = tester.view.physicalSize;
    // Lay everything out first: lazy lists only know the exact extent of
    // children they have built.
    tester.view.physicalSize = Size(size.width, maxHeight);
    await settle();
    final scrollable = find.byType(Scrollable).first;
    final viewportHeight = tester.state<ScrollableState>(scrollable).position.viewportDimension;
    final viewport = tester.renderObject<RenderViewport>(
      find.descendant(of: scrollable, matching: find.byType(Viewport)).first,
    );
    var content = 0.0;
    for (var sliver = viewport.firstChild; sliver != null; sliver = viewport.childAfter(sliver)) {
      content += sliver.geometry!.scrollExtent;
    }
    final chrome = maxHeight - viewportHeight; // app bar, navigation bar
    tester.view.physicalSize = Size(size.width, (chrome + content).clamp(size.height, maxHeight));
    await settle();
    await golden(name);
    tester.view.physicalSize = size;
    await settle();
  }
}

/// Keeps text cursors from blinking so focused fields capture the same way
/// every time.
void deterministicCursors() {
  EditableText.debugDeterministicCursor = true;
  addTearDown(() => EditableText.debugDeterministicCursor = false);
}
