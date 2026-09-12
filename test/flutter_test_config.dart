import 'dart:async';

import 'support/fonts.dart';

/// Runs before every test file under `test/`: loads the real app fonts so
/// text is laid out and painted the way it is on a device.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await loadAppFonts();
  await testMain();
}
