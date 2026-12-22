import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Android draws only the shape of a status-bar icon, in one colour: with
/// the launcher icon it was a plain square. The drawable is named in Dart
/// only, so the build cannot notice when it goes missing.
void main() {
  test('the notification icon exists and is kept in release builds', () {
    const res = 'android/app/src/main/res';
    final dart = File('lib/services/notification_service.dart').readAsStringSync();
    final name = RegExp(r"AndroidInitializationSettings\('@drawable/(\w+)'\)").firstMatch(dart)!.group(1)!;
    expect(File('$res/drawable/$name.xml').existsSync(), isTrue);
    expect(File('$res/raw/keep.xml').readAsStringSync(), contains('@drawable/$name'));
  });
}
