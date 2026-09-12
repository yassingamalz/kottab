import 'package:kottab/utils/arabic_numbers.dart';

/// Arabic date/time formatting helpers (Arabic-Indic digits throughout).
class DateFormatter {
  DateFormatter._();

  static const List<String> _dayNames = [
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  static const List<String> _dayShortNames = ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'];

  static const List<String> _monthNames = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  /// [weekday] follows [DateTime.weekday] (1 = Monday … 7 = Sunday).
  static String getArabicDayName(int weekday) =>
      weekday >= 1 && weekday <= 7 ? _dayNames[weekday - 1] : '';

  static String getArabicDayShortName(int weekday) =>
      weekday >= 1 && weekday <= 7 ? _dayShortNames[weekday - 1] : '';

  static String getArabicMonthName(int month) =>
      month >= 1 && month <= 12 ? _monthNames[month - 1] : '';

  /// e.g. "الخميس، ١١ سبتمبر"
  static String formatArabicDate(DateTime date) =>
      '${getArabicDayName(date.weekday)}، ${ArabicNumbers.toArabicDigits(date.day)} ${getArabicMonthName(date.month)}';

  /// e.g. "١١ سبتمبر ٢٠٢٦"
  static String formatArabicDateWithYear(DateTime date) =>
      '${ArabicNumbers.toArabicDigits(date.day)} ${getArabicMonthName(date.month)} ${ArabicNumbers.toArabicDigits(date.year)}';

  /// e.g. "٢٠:٠٥"
  static String formatArabicTime(DateTime time) =>
      '${ArabicNumbers.toArabicDigits(time.hour)}:${ArabicNumbers.toArabicDigits(time.minute).padLeft(2, '٠')}';

  /// "اليوم" / "أمس" / "قبل ٣ أيام" / "غدًا" / "بعد ٣ أيام" / "٤ مايو"
  static String getRelativeDateString(DateTime date, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final day = DateTime(date.year, date.month, date.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'اليوم';
    if (diff == 1) return 'أمس';
    if (diff == 2) return 'قبل يومين';
    if (diff == -1) return 'غدًا';
    if (diff == -2) return 'بعد يومين';
    if (diff < -2 && diff >= -10) return 'بعد ${ArabicNumbers.toArabicDigits(-diff)} أيام';
    if (diff > 2 && diff <= 10) return 'قبل ${ArabicNumbers.toArabicDigits(diff)} أيام';
    if (diff > 10 && diff <= 30) return 'قبل ${ArabicNumbers.toArabicDigits(diff)} يومًا';
    return '${ArabicNumbers.toArabicDigits(date.day)} ${getArabicMonthName(date.month)}';
  }

  /// "منذ ٥ دقائق" / "منذ ساعتين" / falls back to [getRelativeDateString].
  static String timeAgo(DateTime time, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final diff = n.difference(time);
    if (diff.inMinutes < 1) return 'الآن';
    if (diff.inMinutes < 60) {
      final m = diff.inMinutes;
      if (m == 1) return 'منذ دقيقة';
      if (m == 2) return 'منذ دقيقتين';
      if (m <= 10) return 'منذ ${ArabicNumbers.toArabicDigits(m)} دقائق';
      return 'منذ ${ArabicNumbers.toArabicDigits(m)} دقيقة';
    }
    if (diff.inHours < 24) {
      final h = diff.inHours;
      if (h == 1) return 'منذ ساعة';
      if (h == 2) return 'منذ ساعتين';
      if (h <= 10) return 'منذ ${ArabicNumbers.toArabicDigits(h)} ساعات';
      return 'منذ ${ArabicNumbers.toArabicDigits(h)} ساعة';
    }
    return getRelativeDateString(time, now: n);
  }
}
