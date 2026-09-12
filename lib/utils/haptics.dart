import 'package:flutter/services.dart';

/// Short vibrations for the moments that matter, so the app answers the
/// hand and not only the eye. Gated by the «الاهتزاز عند التفاعل» setting
/// ([enabled] is kept in sync by `AppStore`); a device whose own haptics
/// are off simply ignores the calls.
class Haptics {
  Haptics._();

  static bool enabled = true;

  /// A tick when a choice changes: chips, ticks, slider steps, drag & drop.
  static Future<void> selection() => _run(HapticFeedback.selectionClick);

  /// A firm tap when something was saved.
  static Future<void> impact() => _run(HapticFeedback.mediumImpact);

  /// A double tap for a completed day, a graduated set or a new achievement.
  static Future<void> success() async {
    await _run(HapticFeedback.mediumImpact);
    await _run(HapticFeedback.heavyImpact);
  }

  /// A heavy tap when a destructive action is confirmed.
  static Future<void> warning() => _run(HapticFeedback.heavyImpact);

  static Future<void> _run(Future<void> Function() feedback) async {
    if (!enabled) return;
    try {
      await feedback();
    } catch (_) {
      // No haptics on this platform (tests, desktop, web): nothing to do.
    }
  }
}
