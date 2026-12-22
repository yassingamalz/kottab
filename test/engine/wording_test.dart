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
}
