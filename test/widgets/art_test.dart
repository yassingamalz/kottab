import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A missing picture is only a grey box at run time, and a forgotten one
/// weighs on the APK.
void main() {
  test('every picture of Art exists, and every file in assets/art is used', () {
    final named = RegExp(r"'(assets/art/[^']+)'")
        .allMatches(File('lib/config/art.dart').readAsStringSync())
        .map((m) => m[1]!)
        .toSet();
    final files = Directory('assets/art')
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => f.path.replaceAll('\\', '/'))
        .toSet();
    expect(files, named);
  });
}
