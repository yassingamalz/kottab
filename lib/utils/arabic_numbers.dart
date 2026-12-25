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

  /// Arabic counting: 1 and 2 have forms of their own; the last two digits
  /// decide the rest: 3–10 take the plural («١٠٣ آيات»), 11–99 the
  /// accusative singular ([many]), whole hundreds the singular ([hundred]).
  static String _unit(int n, {required String few, required String many, String? hundred}) {
    final rest = n % 100;
    if (n == 0 || (rest >= 3 && rest <= 10)) return few;
    return rest >= 11 ? many : (hundred ?? many);
  }

  static String _count(
    int n, {
    required String one,
    required String two,
    required String few,
    required String many,
    String? hundred,
  }) {
    if (n == 1) return one;
    if (n == 2) return two;
    return '${toArabicDigits(n)} ${_unit(n, few: few, many: many, hundred: hundred)}';
  }

  /// The word alone, next to a number shown on its own.
  static String verseUnit(int n) => _unit(n, few: 'آيات', many: 'آية');
  static String dayUnit(int n) => n == 0 ? 'يوم' : _unit(n, few: 'أيام', many: 'يومًا', hundred: 'يوم');

  static String formatVerseCount(int n) =>
      _count(n, one: 'آية واحدة', two: 'آيتان', few: 'آيات', many: 'آية');

  static String formatDayCount(int n) =>
      _count(n, one: 'يوم واحد', two: 'يومان', few: 'أيام', many: 'يومًا', hundred: 'يوم');

  /// Verse sets: "مجموعة واحدة", "مجموعتان", "٣ مجموعات", "١١ مجموعة".
  static String formatSetCount(int n) =>
      _count(n, one: 'مجموعة واحدة', two: 'مجموعتان', few: 'مجموعات', many: 'مجموعة');

  /// "إنجاز واحد", "إنجازان", "٣ إنجازات", "١٣ إنجازًا".
  static String formatAchievementCount(int n) =>
      _count(n, one: 'إنجاز واحد', two: 'إنجازان', few: 'إنجازات', many: 'إنجازًا', hundred: 'إنجاز');

  /// Planned tasks: "مهمة واحدة", "مهمتان", "٣ مهام", "١١ مهمة". After a
  /// preposition the dual is "مهمتين" ([genitive]).
  static String formatTaskCount(int n, {bool genitive = false}) =>
      _count(n, one: 'مهمة واحدة', two: genitive ? 'مهمتين' : 'مهمتان', few: 'مهام', many: 'مهمة');

  /// "سورة واحدة", "سورتان" ("سورتين" as an object), "٣ سور", "١١ سورة".
  static String formatSurahCount(int n, {bool genitive = false}) =>
      _count(n, one: 'سورة واحدة', two: genitive ? 'سورتين' : 'سورتان', few: 'سور', many: 'سورة');

  static String formatSessionCount(int n) =>
      _count(n, one: 'جلسة واحدة', two: 'جلستان', few: 'جلسات', many: 'جلسة');

  static String formatReviewCount(int n) =>
      _count(n, one: 'مراجعة واحدة', two: 'مراجعتان', few: 'مراجعات', many: 'مراجعة');

  /// Recitation mistakes: "خطأ واحد", "خطآن", "٣ أخطاء", "١١ خطأً".
  static String formatMistakeCount(int n) =>
      _count(n, one: 'خطأ واحد', two: 'خطآن', few: 'أخطاء', many: 'خطأً', hundred: 'خطأ');

  /// "كلمة واحدة", "كلمتان", "٣ كلمات", "١١ كلمة".
  static String formatWordCount(int n) =>
      _count(n, one: 'كلمة واحدة', two: 'كلمتان', few: 'كلمات', many: 'كلمة');

  /// A length of time as an estimate, coarser the further away it is: days up
  /// to two weeks, then weeks, months, and half years. «نحو ٣ أسابيع»,
  /// «نحو سنتين ونصف».
  static String formatEstimate(int days) {
    String about(int n, String one, String two, String few, String many) =>
        'نحو ${_count(n, one: one, two: two, few: few, many: many)}';
    if (days <= 1) return 'يوم واحد';
    if (days <= 14) return about(days, 'يوم', 'يومين', 'أيام', 'يومًا');
    if (days <= 60) return about((days / 7).round(), 'أسبوع', 'أسبوعين', 'أسابيع', 'أسبوعًا');
    final months = (days / 30.44).round();
    if (months < 12) return about(months, 'شهر', 'شهرين', 'أشهر', 'شهرًا');
    final halves = (days / 182.6).round();
    final years = about(halves ~/ 2, 'سنة', 'سنتين', 'سنوات', 'سنة');
    return halves.isOdd ? '$years ونصف' : years;
  }

  /// How often, after a verb: "مرة واحدة", "مرتين", "٣ مرات", "١١ مرة".
  static String formatTimes(int n) =>
      _count(n, one: 'مرة واحدة', two: 'مرتين', few: 'مرات', many: 'مرة');
}
