import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers every font listed in the test asset bundle's `FontManifest.json`
/// (the bundled Cairo/Amiri families and the Material icon font) so widget
/// and golden tests render real glyphs instead of the "Ahem" placeholder
/// squares that `flutter test` uses by default.
///
/// This matters for two reasons: Arabic text in goldens is only useful when
/// it is readable, and Cairo's tall line metrics (not Ahem's) are what decide
/// whether a layout overflows on a phone.
Future<void> loadAppFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final family = entry['family'] as String;
    final loader = FontLoader(family);
    for (final font in (entry['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}
