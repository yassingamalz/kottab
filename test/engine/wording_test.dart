import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/utils/arabic_numbers.dart';

void main() {
  test('surahs named after a form-VII verbal noun are written with hamzat al-waṣl', () {
    expect(QuranData.getSurahById(82).arabicName, 'الانفطار');
    expect(QuranData.getSurahById(84).arabicName, 'الانشقاق');
  });

  test('achievement counts agree with their number', () {
    expect(
      [for (final n in [1, 2, 3, 10, 11, 13]) ArabicNumbers.formatAchievementCount(n)],
      ['إنجاز واحد', 'إنجازان', '٣ إنجازات', '١٠ إنجازات', '١١ إنجازًا', '١٣ إنجازًا'],
    );
  });

  test('counts follow the last two digits', () {
    expect(
      [for (final n in [0, 1, 2, 7, 11, 100, 103, 209, 286]) ArabicNumbers.formatVerseCount(n)],
      ['٠ آيات', 'آية واحدة', 'آيتان', '٧ آيات', '١١ آية', '١٠٠ آية', '١٠٣ آيات', '٢٠٩ آيات', '٢٨٦ آية'],
    );
    expect(ArabicNumbers.formatTaskCount(1, genitive: true), 'مهمة واحدة');
    expect(ArabicNumbers.formatTaskCount(2, genitive: true), 'مهمتين');
    expect(ArabicNumbers.formatDayCount(100), '١٠٠ يوم');
    expect(
      [for (final n in [1, 2, 3, 38]) ArabicNumbers.formatSurahCount(n)],
      ['سورة واحدة', 'سورتان', '٣ سور', '٣٨ سورة'],
    );
    expect(ArabicNumbers.formatSessionCount(20), '٢٠ جلسة');
    expect(ArabicNumbers.formatReviewCount(4), '٤ مراجعات');
  });
}
