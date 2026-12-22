import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

/// Android shows only the middle of an adaptive icon, cut to the shape the
/// phone uses. The drawing must stay inside the part every shape keeps: a
/// circle of 66 out of 108. It once filled the whole picture and lost the
/// crescent and the sides of the book.
void main() {
  const res = 'android/app/src/main/res';
  for (final density in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi']) {
    testWidgets('the launcher icon is not cut off ($density)', (tester) async {
      await tester.runAsync(() async {
        final bytes = File('$res/drawable-$density/ic_launcher_foreground.png').readAsBytesSync();
        final image = (await (await ui.instantiateImageCodec(bytes)).getNextFrame()).image;
        final data = (await image.toByteData())!;
        final centre = (image.width - 1) / 2;
        var farthest = 0.0;
        for (var y = 0; y < image.height; y++) {
          for (var x = 0; x < image.width; x++) {
            if (data.getUint8((y * image.width + x) * 4 + 3) < 32) continue;
            farthest = max(farthest, sqrt(pow(x - centre, 2) + pow(y - centre, 2)));
          }
        }
        expect(farthest, greaterThan(image.width * 0.25), reason: 'the drawing is there');
        expect(farthest, lessThanOrEqualTo(image.width * 33 / 108 + 0.5));
      });
    });
  }
}
