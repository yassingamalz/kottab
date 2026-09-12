import 'package:kottab/data/quran_data.dart';

/// Muṣḥaf divisions: the 240 rubʿ al-ḥizb (quarter-ḥizb) starts — eight per
/// juz, four per ḥizb — used for the "share of a ḥizb per day" pace.
///
/// Source: Tanzil Quran metadata (quran-data.xml), © 2008–2009 Tanzil.info,
/// licensed CC-BY (credited in the About screen). Ayah numbering is Hafs, the
/// same as [QuranData].
class QuranDivisions {
  QuranDivisions._();

  static const int rubCount = 240;
  static const int hizbCount = 60;
  static const int juzCount = 30;

  /// `(surahId, ayah)` of the first ayah of rubʿ *i + 1*.
  static const List<(int, int)> rubStarts = [
    // Juz 1
    (1, 1), (2, 26), (2, 44), (2, 60), (2, 75), (2, 92), (2, 106), (2, 124),
    // Juz 2
    (2, 142), (2, 158), (2, 177), (2, 189), (2, 203), (2, 219), (2, 233), (2, 243),
    // Juz 3
    (2, 253), (2, 263), (2, 272), (2, 283), (3, 15), (3, 33), (3, 52), (3, 75),
    // Juz 4
    (3, 93), (3, 113), (3, 133), (3, 153), (3, 171), (3, 186), (4, 1), (4, 12),
    // Juz 5
    (4, 24), (4, 36), (4, 58), (4, 74), (4, 88), (4, 100), (4, 114), (4, 135),
    // Juz 6
    (4, 148), (4, 163), (5, 1), (5, 12), (5, 27), (5, 41), (5, 51), (5, 67),
    // Juz 7
    (5, 82), (5, 97), (5, 109), (6, 13), (6, 36), (6, 59), (6, 74), (6, 95),
    // Juz 8
    (6, 111), (6, 127), (6, 141), (6, 151), (7, 1), (7, 31), (7, 47), (7, 65),
    // Juz 9
    (7, 88), (7, 117), (7, 142), (7, 156), (7, 171), (7, 189), (8, 1), (8, 22),
    // Juz 10
    (8, 41), (8, 61), (9, 1), (9, 19), (9, 34), (9, 46), (9, 60), (9, 75),
    // Juz 11
    (9, 93), (9, 111), (9, 122), (10, 11), (10, 26), (10, 53), (10, 71), (10, 90),
    // Juz 12
    (11, 6), (11, 24), (11, 41), (11, 61), (11, 84), (11, 108), (12, 7), (12, 30),
    // Juz 13
    (12, 53), (12, 77), (12, 101), (13, 5), (13, 19), (13, 35), (14, 10), (14, 28),
    // Juz 14
    (15, 1), (15, 50), (16, 1), (16, 30), (16, 51), (16, 75), (16, 90), (16, 111),
    // Juz 15
    (17, 1), (17, 23), (17, 50), (17, 70), (17, 99), (18, 17), (18, 32), (18, 51),
    // Juz 16
    (18, 75), (18, 99), (19, 22), (19, 59), (20, 1), (20, 55), (20, 83), (20, 111),
    // Juz 17
    (21, 1), (21, 29), (21, 51), (21, 83), (22, 1), (22, 19), (22, 38), (22, 60),
    // Juz 18
    (23, 1), (23, 36), (23, 75), (24, 1), (24, 21), (24, 35), (24, 53), (25, 1),
    // Juz 19
    (25, 21), (25, 53), (26, 1), (26, 52), (26, 111), (26, 181), (27, 1), (27, 27),
    // Juz 20
    (27, 56), (27, 82), (28, 12), (28, 29), (28, 51), (28, 76), (29, 1), (29, 26),
    // Juz 21
    (29, 46), (30, 1), (30, 31), (30, 54), (31, 22), (32, 11), (33, 1), (33, 18),
    // Juz 22
    (33, 31), (33, 51), (33, 60), (34, 10), (34, 24), (34, 46), (35, 15), (35, 41),
    // Juz 23
    (36, 28), (36, 60), (37, 22), (37, 83), (37, 145), (38, 21), (38, 52), (39, 8),
    // Juz 24
    (39, 32), (39, 53), (40, 1), (40, 21), (40, 41), (40, 66), (41, 9), (41, 25),
    // Juz 25
    (41, 47), (42, 13), (42, 27), (42, 51), (43, 24), (43, 57), (44, 17), (45, 12),
    // Juz 26
    (46, 1), (46, 21), (47, 10), (47, 33), (48, 18), (49, 1), (49, 14), (50, 27),
    // Juz 27
    (51, 31), (52, 24), (53, 26), (54, 9), (55, 1), (56, 1), (56, 75), (57, 16),
    // Juz 28
    (58, 1), (58, 14), (59, 11), (60, 7), (62, 1), (63, 4), (65, 1), (66, 1),
    // Juz 29
    (67, 1), (68, 1), (69, 1), (70, 19), (72, 1), (73, 20), (75, 1), (76, 19),
    // Juz 30
    (78, 1), (80, 1), (82, 1), (84, 1), (87, 1), (90, 1), (94, 1), (100, 9),
  ];

  /// Ayah numbers at which a rubʿ starts inside surah [surahId], ascending
  /// (the first ayah of the surah is listed only when a rubʿ starts there).
  static List<int> rubStartsIn(int surahId) =>
      [for (final (s, a) in rubStarts) if (s == surahId) a];

  static List<int>? _surahOffsets;
  static List<int>? _rubOffsets;

  /// Number of ayat before surah [surahId] in the muṣḥaf.
  static int _offsetOf(int surahId) {
    if (_surahOffsets == null) {
      final offsets = <int>[0];
      for (final s in QuranData.getAllSurahs()) {
        offsets.add(offsets.last + s.verseCount);
      }
      _surahOffsets = offsets;
    }
    return _surahOffsets![surahId - 1];
  }

  /// 1-based position of an ayah in the whole Quran (1 … 6236).
  static int globalIndex(int surahId, int ayah) => _offsetOf(surahId) + ayah;

  static int get totalVerses => _offsetOf(114) + QuranData.getSurahById(114).verseCount;

  static int _rubStartIndex(int rub) {
    _rubOffsets ??= [for (final (s, a) in rubStarts) globalIndex(s, a)];
    return _rubOffsets![rub - 1];
  }

  /// The rubʿ (1 … 240) that contains the ayah.
  static int rubOf(int surahId, int ayah) {
    final g = globalIndex(surahId, ayah);
    var lo = 1, hi = rubCount;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      if (_rubStartIndex(mid) <= g) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  /// The ḥizb (1 … 60) that contains the ayah.
  static int hizbOf(int surahId, int ayah) => (rubOf(surahId, ayah) - 1) ~/ 4 + 1;

  /// The juz (1 … 30) that contains the ayah.
  static int juzOf(int surahId, int ayah) => (rubOf(surahId, ayah) - 1) ~/ 8 + 1;

  /// Ayat from the ayah at [surahId]:[ayah] (inclusive) up to the start of
  /// the [count]-th rubʿ marker after it (exclusive): the portion "to the end
  /// of this rubʿ" for `count == 1`, "to the end of the next one" for 2, and
  /// so on. Runs to the end of the Quran when there are not enough markers
  /// left.
  static int versesToRubEnd(int surahId, int ayah, int count) {
    final g = globalIndex(surahId, ayah);
    final target = rubOf(surahId, ayah) + count;
    if (target > rubCount) return totalVerses - g + 1;
    return _rubStartIndex(target) - g;
  }
}
