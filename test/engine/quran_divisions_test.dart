import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/data/quran_divisions.dart';

void main() {
  test('240 rubʿ starts, strictly increasing, inside their surahs', () {
    expect(QuranDivisions.rubStarts.length, QuranDivisions.rubCount);
    var previous = 0;
    for (final (surah, ayah) in QuranDivisions.rubStarts) {
      expect(QuranData.isValidSurahId(surah), isTrue);
      expect(ayah, inInclusiveRange(1, QuranData.getSurahById(surah).verseCount));
      final g = QuranDivisions.globalIndex(surah, ayah);
      expect(g, greaterThan(previous));
      previous = g;
    }
    expect(QuranDivisions.totalVerses, 6236);
  });

  test('every eighth rubʿ is a juz start (well-known anchors)', () {
    const juzStarts = <int, (int, int)>{
      1: (1, 1),
      2: (2, 142),
      3: (2, 253),
      4: (3, 93),
      5: (4, 24),
      10: (8, 41),
      15: (17, 1),
      16: (18, 75),
      20: (27, 56),
      26: (46, 1),
      30: (78, 1),
    };
    juzStarts.forEach((juz, start) {
      expect(QuranDivisions.rubStarts[(juz - 1) * 8], start, reason: 'juz $juz');
      expect(QuranDivisions.juzOf(start.$1, start.$2), juz);
    });
    // The ayah before a juz start belongs to the previous juz.
    expect(QuranDivisions.juzOf(2, 141), 1);
    expect(QuranDivisions.juzOf(77, 50), 29);
    expect(QuranDivisions.juzOf(114, 6), 30);
  });

  test('rubʿ / ḥizb lookups', () {
    expect(QuranDivisions.rubOf(1, 1), 1);
    expect(QuranDivisions.rubOf(2, 25), 1);
    expect(QuranDivisions.rubOf(2, 26), 2);
    expect(QuranDivisions.hizbOf(2, 26), 1);
    expect(QuranDivisions.hizbOf(2, 75), 2, reason: 'rubʿ 5 opens ḥizb 2');
    expect(QuranDivisions.rubOf(114, 6), 240);
    expect(QuranDivisions.hizbOf(114, 6), 60);
  });

  test('versesToRubEnd counts to the k-th marker, or to the end of the Quran', () {
    // Rubʿ 2 is 2:26 – 2:43 (18 ayat).
    expect(QuranDivisions.versesToRubEnd(2, 26, 1), 18);
    // From mid-rubʿ: the rest of it.
    expect(QuranDivisions.versesToRubEnd(2, 30, 1), 14);
    // Half a ḥizb from 2:26: to 2:60.
    expect(QuranDivisions.versesToRubEnd(2, 26, 2), 34);
    // A whole ḥizb from the start of the Quran ends where ḥizb 2 starts (2:75).
    expect(QuranDivisions.versesToRubEnd(1, 1, 4), 7 + 74);
    // Near the end there are no more markers: run to 114:6.
    expect(QuranDivisions.versesToRubEnd(112, 1, 4), 4 + 5 + 6);
    expect(QuranDivisions.versesToRubEnd(114, 6, 1), 1);
  });
}
