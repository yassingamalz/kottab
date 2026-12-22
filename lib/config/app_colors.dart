import 'package:flutter/material.dart';

class AppColors {
  // Primary colors
  static const Color primary = Color(0xFF059669);
  static const Color primaryLight = Color(0xFFD1FAE5);
  static const Color blue = Color(0xFF2563EB);
  static const Color blueLight = Color(0xFFE0F2FE);
  static const Color purple = Color(0xFF7C3AED);
  static const Color purpleLight = Color(0xFFF3E8FF);
  static const Color amber = Color(0xFFF59E0B);
  static const Color amberLight = Color(0xFFFEF3C7);

  // Secondary colors (for recent review)
  static const Color secondary = Color(0xFF0EA5E9);
  static const Color secondaryLight = Color(0xFFE0F7FF);
  
  // Tertiary colors (for old review)
  static const Color tertiary = Color(0xFF8B5CF6);
  static const Color tertiaryLight = Color(0xFFF3E8FF);
  
  /// The emerald ground behind the main tabs (left → right).
  static const List<Color> header = [Color(0xFF05523F), Color(0xFF056B4E)];
  static const List<Color> headerDark = [Color(0xFF033929), Color(0xFF034A35)];

  /// Small accents on [header].
  static const Color gold = Color(0xFFE3B65B);

  /// Text on [header].
  static const Color onHeader = Colors.white;
  static const Color onHeaderSoft = Color(0xFFD5EFE4);

  /// Overdue labels.
  static const Color danger = Color(0xFFEF4444);

  /// The accents above are for rings, borders and tints. As text, or under
  /// white text, they miss the 4.5:1 that small text needs (amber on its own
  /// tint is 1.96:1), so those uses go through [fill] and [KottabColors.ink].
  static final Map<Color, Color> _strong = {
    primary: const Color(0xFF047252),
    amber: const Color(0xFFA84D08),
    secondary: const Color(0xFF0369A1),
    tertiary: const Color(0xFF6D28D9),
    blue: const Color(0xFF1D4ED8),
    purple: const Color(0xFF6D28D9),
    danger: const Color(0xFFBE1C1C),
  };

  static final Map<Color, Color> _bright = {
    primary: const Color(0xFF34D399),
    amber: const Color(0xFFFBBF24),
    secondary: const Color(0xFF5CC9FA),
    tertiary: const Color(0xFFC4B5FD),
    blue: const Color(0xFF93C5FD),
    purple: const Color(0xFFC4B5FD),
    danger: const Color(0xFFFCA5A5),
  };

  /// The shade of [accent] to put white text or icons on (both themes).
  static Color fill(Color accent) => _strong[accent] ?? accent;

  // Neutrals
  static const Color background = Color(0xFFFAF8F2);
  static const Color card = Colors.white;
  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF4B5563);
  static const Color textTertiary = Color(0xFF626A76);
  static const Color border = Color(0xFFE8E5DB);
  static const Color divider = Color(0xFFF0EEE6);

  // Dark mode colors
  static const Color darkBackground = Color(0xFF0B1512);
  static const Color darkCard = Color(0xFF13211D);
  static const Color darkTextPrimary = Color(0xFFF9FAFB);
  static const Color darkTextSecondary = Color(0xFFD1D5DB);
  static const Color darkTextTertiary = Color(0xFF9CA3AF);
  static const Color darkBorder = Color(0xFF263A33);
  static const Color darkDivider = Color(0xFF20322C);
}

/// Brightness-aware neutral colours. Widgets must read these (or
/// `Theme.of(context)`) instead of hardcoding `Colors.white`, so that the
/// dark theme actually applies.
class KottabColors {
  final Color background;
  final Color card;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color border;
  final Color divider;

  /// Unfilled part of a progress ring.
  Color get track => border;

  /// Very light fill for chips, summaries and inactive tracks.
  final Color subtleFill;

  const KottabColors._({
    required this.background,
    required this.card,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.border,
    required this.divider,
    required this.subtleFill,
  });

  static const light = KottabColors._(
    background: AppColors.background,
    card: AppColors.card,
    textPrimary: AppColors.textPrimary,
    textSecondary: AppColors.textSecondary,
    textTertiary: AppColors.textTertiary,
    border: AppColors.border,
    divider: AppColors.divider,
    subtleFill: Color(0xFFF4F2EB),
  );

  static const dark = KottabColors._(
    background: AppColors.darkBackground,
    card: AppColors.darkCard,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textTertiary: AppColors.darkTextTertiary,
    border: AppColors.darkBorder,
    divider: AppColors.darkDivider,
    subtleFill: Color(0xFF1B2C27),
  );

  /// The shade of [accent] for text and icons on a card, the background,
  /// [subtleFill] or the accent's own [tint]. Neutral colours pass through.
  Color ink(Color accent) =>
      (this == dark ? AppColors._bright : AppColors._strong)[accent] ?? accent;

  /// Tint for a coloured lane/status chip that stays readable in the dark.
  Color tint(Color color) => this == dark
      ? color.withValues(alpha: 0.18)
      : color.withValues(alpha: 0.12);
}

extension KottabColorsContext on BuildContext {
  KottabColors get kColors => Theme.of(this).brightness == Brightness.dark
      ? KottabColors.dark
      : KottabColors.light;

  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

/// Colours of the three lanes, used consistently across the app.
class LaneColors {
  LaneColors._();
  static const Color newMemorization = AppColors.primary;
  static const Color recentReview = AppColors.secondary;
  static const Color oldReview = AppColors.tertiary;
}
