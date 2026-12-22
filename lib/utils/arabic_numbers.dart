/// Arabic-Indic digit formatting.
class ArabicNumbers {
  ArabicNumbers._();

  static const List<String> _digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

  /// Replaces every Western digit in [text] with its Arabic-Indic form.
  static String convertDigits(String text) => text.replaceAllMapped(
        RegExp('[0-9]'),
        (m) => _digits[m[0]!.codeUnitAt(0) - 0x30],
      );

  static String toArabicDigits(int number) => convertDigits(number.toString());

  /// 0.0–1.0 → "٤٥٪"; keeps one or two decimals only for values below 1 %.
  static String formatPercentage(double fraction) {
    final value = (fraction.abs() * 100);
    final String formatted;
    if (value == 0) {
      formatted = '0';
    } else if (value < 0.1) {
      formatted = value.toStringAsFixed(2);
    } else if (value < 1) {
      formatted = value.toStringAsFixed(1);
    } else {
      formatted = value.toStringAsFixed(0);
    }
    return '${convertDigits(formatted)}٪';
  }

  static String formatVerseCount(int count) {
    if (count == 1) return 'آية واحدة';
    if (count == 2) return 'آيتان';
    if (count <= 10) return '${toArabicDigits(count)} آيات';
    return '${toArabicDigits(count)} آية';
  }

  static String formatDayCount(int count) {
    if (count == 1) return 'يوم واحد';
    if (count == 2) return 'يومان';
    if (count <= 10) return '${toArabicDigits(count)} أيام';
    return '${toArabicDigits(count)} يومًا';
  }

  /// Verse sets: "مجموعة واحدة", "مجموعتان", "٣ مجموعات", "١١ مجموعة".
  static String formatSetCount(int count) {
    if (count == 1) return 'مجموعة واحدة';
    if (count == 2) return 'مجموعتان';
    if (count <= 10) return '${toArabicDigits(count)} مجموعات';
    return '${toArabicDigits(count)} مجموعة';
  }

  /// "إنجاز واحد", "إنجازان", "٣ إنجازات", "١٣ إنجازًا".
  static String formatAchievementCount(int count) {
    if (count == 1) return 'إنجاز واحد';
    if (count == 2) return 'إنجازان';
    if (count <= 10) return '${toArabicDigits(count)} إنجازات';
    return '${toArabicDigits(count)} إنجازًا';
  }

  /// Planned tasks: "مهمة واحدة", "مهمتان", "٣ مهام", "١١ مهمة".
  static String formatTaskCount(int count) {
    if (count == 1) return 'مهمة واحدة';
    if (count == 2) return 'مهمتان';
    if (count <= 10) return '${toArabicDigits(count)} مهام';
    return '${toArabicDigits(count)} مهمة';
  }
}
