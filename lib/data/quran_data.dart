import 'package:kottab/data/quran_divisions.dart';
import 'package:kottab/models/surah_model.dart';
import 'package:kottab/models/verse_set_model.dart';

/// Static Quran metadata (114 surahs, Hafs/Kufi ayah counts) and the fixed
/// division of every surah into verse sets (887 sets, cut at the rubʿ
/// al-ḥizb starts so a rubʿ is always made of whole sets).
class QuranData {
  QuranData._();

  static List<Surah>? _surahs;
  static Map<int, List<VerseSet>>? _setsBySurah;
  static Map<String, VerseSet>? _setsById;

  /// All surahs in mushaf order (without state). Cached.
  static List<Surah> getAllSurahs() => _surahs ??= _buildSurahs();

  static List<Surah> _buildSurahs() {
    return [
      const Surah(
        id: 1,
        name: "Al-Fatihah",
        arabicName: "الفاتحة",
        verseCount: 7,
      ),
      const Surah(
        id: 2,
        name: "Al-Baqarah",
        arabicName: "البقرة",
        verseCount: 286,
      ),
      const Surah(
        id: 3,
        name: "Aal-E-Imran",
        arabicName: "آل عمران",
        verseCount: 200,
      ),
      const Surah(
        id: 4,
        name: "An-Nisa",
        arabicName: "النساء",
        verseCount: 176,
      ),
      const Surah(
        id: 5,
        name: "Al-Ma'idah",
        arabicName: "المائدة",
        verseCount: 120,
      ),
      const Surah(
        id: 6,
        name: "Al-An'am",
        arabicName: "الأنعام",
        verseCount: 165,
      ),
      const Surah(
        id: 7,
        name: "Al-A'raf",
        arabicName: "الأعراف",
        verseCount: 206,
      ),
      const Surah(
        id: 8,
        name: "Al-Anfal",
        arabicName: "الأنفال",
        verseCount: 75,
      ),
      const Surah(
        id: 9,
        name: "At-Tawbah",
        arabicName: "التوبة",
        verseCount: 129,
      ),
      const Surah(
        id: 10,
        name: "Yunus",
        arabicName: "يونس",
        verseCount: 109,
      ),
      const Surah(
        id: 11,
        name: "Hud",
        arabicName: "هود",
        verseCount: 123,
      ),
      const Surah(
        id: 12,
        name: "Yusuf",
        arabicName: "يوسف",
        verseCount: 111,
      ),
      const Surah(
        id: 13,
        name: "Ar-Ra'd",
        arabicName: "الرعد",
        verseCount: 43,
      ),
      const Surah(
        id: 14,
        name: "Ibrahim",
        arabicName: "إبراهيم",
        verseCount: 52,
      ),
      const Surah(
        id: 15,
        name: "Al-Hijr",
        arabicName: "الحجر",
        verseCount: 99,
      ),
      const Surah(
        id: 16,
        name: "An-Nahl",
        arabicName: "النحل",
        verseCount: 128,
      ),
      const Surah(
        id: 17,
        name: "Al-Isra",
        arabicName: "الإسراء",
        verseCount: 111,
      ),
      const Surah(
        id: 18,
        name: "Al-Kahf",
        arabicName: "الكهف",
        verseCount: 110,
      ),
      const Surah(
        id: 19,
        name: "Maryam",
        arabicName: "مريم",
        verseCount: 98,
      ),
      const Surah(
        id: 20,
        name: "Ta-Ha",
        arabicName: "طه",
        verseCount: 135,
      ),
      const Surah(
        id: 21,
        name: "Al-Anbiya",
        arabicName: "الأنبياء",
        verseCount: 112,
      ),
      const Surah(
        id: 22,
        name: "Al-Hajj",
        arabicName: "الحج",
        verseCount: 78,
      ),
      const Surah(
        id: 23,
        name: "Al-Mu'minun",
        arabicName: "المؤمنون",
        verseCount: 118,
      ),
      const Surah(
        id: 24,
        name: "An-Nur",
        arabicName: "النور",
        verseCount: 64,
      ),
      const Surah(
        id: 25,
        name: "Al-Furqan",
        arabicName: "الفرقان",
        verseCount: 77,
      ),
      const Surah(
        id: 26,
        name: "Ash-Shu'ara",
        arabicName: "الشعراء",
        verseCount: 227,
      ),
      const Surah(
        id: 27,
        name: "An-Naml",
        arabicName: "النمل",
        verseCount: 93,
      ),
      const Surah(
        id: 28,
        name: "Al-Qasas",
        arabicName: "القصص",
        verseCount: 88,
      ),
      const Surah(
        id: 29,
        name: "Al-Ankabut",
        arabicName: "العنكبوت",
        verseCount: 69,
      ),
      const Surah(
        id: 30,
        name: "Ar-Rum",
        arabicName: "الروم",
        verseCount: 60,
      ),
      const Surah(
        id: 31,
        name: "Luqman",
        arabicName: "لقمان",
        verseCount: 34,
      ),
      const Surah(
        id: 32,
        name: "As-Sajdah",
        arabicName: "السجدة",
        verseCount: 30,
      ),
      const Surah(
        id: 33,
        name: "Al-Ahzab",
        arabicName: "الأحزاب",
        verseCount: 73,
      ),
      const Surah(
        id: 34,
        name: "Saba",
        arabicName: "سبأ",
        verseCount: 54,
      ),
      const Surah(
        id: 35,
        name: "Fatir",
        arabicName: "فاطر",
        verseCount: 45,
      ),
      const Surah(
        id: 36,
        name: "Ya-Sin",
        arabicName: "يس",
        verseCount: 83,
      ),
      const Surah(
        id: 37,
        name: "As-Saffat",
        arabicName: "الصافات",
        verseCount: 182,
      ),
      const Surah(
        id: 38,
        name: "Sad",
        arabicName: "ص",
        verseCount: 88,
      ),
      const Surah(
        id: 39,
        name: "Az-Zumar",
        arabicName: "الزمر",
        verseCount: 75,
      ),
      const Surah(
        id: 40,
        name: "Ghafir",
        arabicName: "غافر",
        verseCount: 85,
      ),
      const Surah(
        id: 41,
        name: "Fussilat",
        arabicName: "فصلت",
        verseCount: 54,
      ),
      const Surah(
        id: 42,
        name: "Ash-Shura",
        arabicName: "الشورى",
        verseCount: 53,
      ),
      const Surah(
        id: 43,
        name: "Az-Zukhruf",
        arabicName: "الزخرف",
        verseCount: 89,
      ),
      const Surah(
        id: 44,
        name: "Ad-Dukhan",
        arabicName: "الدخان",
        verseCount: 59,
      ),
      const Surah(
        id: 45,
        name: "Al-Jathiyah",
        arabicName: "الجاثية",
        verseCount: 37,
      ),
      const Surah(
        id: 46,
        name: "Al-Ahqaf",
        arabicName: "الأحقاف",
        verseCount: 35,
      ),
      const Surah(
        id: 47,
        name: "Muhammad",
        arabicName: "محمد",
        verseCount: 38,
      ),
      const Surah(
        id: 48,
        name: "Al-Fath",
        arabicName: "الفتح",
        verseCount: 29,
      ),
      const Surah(
        id: 49,
        name: "Al-Hujurat",
        arabicName: "الحجرات",
        verseCount: 18,
      ),
      const Surah(
        id: 50,
        name: "Qaf",
        arabicName: "ق",
        verseCount: 45,
      ),
      const Surah(
        id: 51,
        name: "Adh-Dhariyat",
        arabicName: "الذاريات",
        verseCount: 60,
      ),
      const Surah(
        id: 52,
        name: "At-Tur",
        arabicName: "الطور",
        verseCount: 49,
      ),
      const Surah(
        id: 53,
        name: "An-Najm",
        arabicName: "النجم",
        verseCount: 62,
      ),
      const Surah(
        id: 54,
        name: "Al-Qamar",
        arabicName: "القمر",
        verseCount: 55,
      ),
      const Surah(
        id: 55,
        name: "Ar-Rahman",
        arabicName: "الرحمن",
        verseCount: 78,
      ),
      const Surah(
        id: 56,
        name: "Al-Waqi'ah",
        arabicName: "الواقعة",
        verseCount: 96,
      ),
      const Surah(
        id: 57,
        name: "Al-Hadid",
        arabicName: "الحديد",
        verseCount: 29,
      ),
      const Surah(
        id: 58,
        name: "Al-Mujadila",
        arabicName: "المجادلة",
        verseCount: 22,
      ),
      const Surah(
        id: 59,
        name: "Al-Hashr",
        arabicName: "الحشر",
        verseCount: 24,
      ),
      const Surah(
        id: 60,
        name: "Al-Mumtahanah",
        arabicName: "الممتحنة",
        verseCount: 13,
      ),
      const Surah(
        id: 61,
        name: "As-Saf",
        arabicName: "الصف",
        verseCount: 14,
      ),
      const Surah(
        id: 62,
        name: "Al-Jumu'ah",
        arabicName: "الجمعة",
        verseCount: 11,
      ),
      const Surah(
        id: 63,
        name: "Al-Munafiqun",
        arabicName: "المنافقون",
        verseCount: 11,
      ),
      const Surah(
        id: 64,
        name: "At-Taghabun",
        arabicName: "التغابن",
        verseCount: 18,
      ),
      const Surah(
        id: 65,
        name: "At-Talaq",
        arabicName: "الطلاق",
        verseCount: 12,
      ),
      const Surah(
        id: 66,
        name: "At-Tahrim",
        arabicName: "التحريم",
        verseCount: 12,
      ),
      const Surah(
        id: 67,
        name: "Al-Mulk",
        arabicName: "الملك",
        verseCount: 30,
      ),
      const Surah(
        id: 68,
        name: "Al-Qalam",
        arabicName: "القلم",
        verseCount: 52,
      ),
      const Surah(
        id: 69,
        name: "Al-Haqqah",
        arabicName: "الحاقة",
        verseCount: 52,
      ),
      const Surah(
        id: 70,
        name: "Al-Ma'arij",
        arabicName: "المعارج",
        verseCount: 44,
      ),
      const Surah(
        id: 71,
        name: "Nuh",
        arabicName: "نوح",
        verseCount: 28,
      ),
      const Surah(
        id: 72,
        name: "Al-Jinn",
        arabicName: "الجن",
        verseCount: 28,
      ),
      const Surah(
        id: 73,
        name: "Al-Muzzammil",
        arabicName: "المزمل",
        verseCount: 20,
      ),
      const Surah(
        id: 74,
        name: "Al-Muddathir",
        arabicName: "المدثر",
        verseCount: 56,
      ),
      const Surah(
        id: 75,
        name: "Al-Qiyamah",
        arabicName: "القيامة",
        verseCount: 40,
      ),
      const Surah(
        id: 76,
        name: "Al-Insan",
        arabicName: "الإنسان",
        verseCount: 31,
      ),
      const Surah(
        id: 77,
        name: "Al-Mursalat",
        arabicName: "المرسلات",
        verseCount: 50,
      ),
      const Surah(
        id: 78,
        name: "An-Naba",
        arabicName: "النبأ",
        verseCount: 40,
      ),
      const Surah(
        id: 79,
        name: "An-Nazi'at",
        arabicName: "النازعات",
        verseCount: 46,
      ),
      const Surah(
        id: 80,
        name: "Abasa",
        arabicName: "عبس",
        verseCount: 42,
      ),
      const Surah(
        id: 81,
        name: "At-Takwir",
        arabicName: "التكوير",
        verseCount: 29,
      ),
      const Surah(
        id: 82,
        name: "Al-Infitar",
        arabicName: "الانفطار",
        verseCount: 19,
      ),
      const Surah(
        id: 83,
        name: "Al-Mutaffifin",
        arabicName: "المطففين",
        verseCount: 36,
      ),
      const Surah(
        id: 84,
        name: "Al-Inshiqaq",
        arabicName: "الانشقاق",
        verseCount: 25,
      ),
      const Surah(
        id: 85,
        name: "Al-Buruj",
        arabicName: "البروج",
        verseCount: 22,
      ),
      const Surah(
        id: 86,
        name: "At-Tariq",
        arabicName: "الطارق",
        verseCount: 17,
      ),
      const Surah(
        id: 87,
        name: "Al-A'la",
        arabicName: "الأعلى",
        verseCount: 19,
      ),
      const Surah(
        id: 88,
        name: "Al-Ghashiyah",
        arabicName: "الغاشية",
        verseCount: 26,
      ),
      const Surah(
        id: 89,
        name: "Al-Fajr",
        arabicName: "الفجر",
        verseCount: 30,
      ),
      const Surah(
        id: 90,
        name: "Al-Balad",
        arabicName: "البلد",
        verseCount: 20,
      ),
      const Surah(
        id: 91,
        name: "Ash-Shams",
        arabicName: "الشمس",
        verseCount: 15,
      ),
      const Surah(
        id: 92,
        name: "Al-Lail",
        arabicName: "الليل",
        verseCount: 21,
      ),
      const Surah(
        id: 93,
        name: "Ad-Duha",
        arabicName: "الضحى",
        verseCount: 11,
      ),
      const Surah(
        id: 94,
        name: "Ash-Sharh",
        arabicName: "الشرح",
        verseCount: 8,
      ),
      const Surah(
        id: 95,
        name: "At-Tin",
        arabicName: "التين",
        verseCount: 8,
      ),
      const Surah(
        id: 96,
        name: "Al-Alaq",
        arabicName: "العلق",
        verseCount: 19,
      ),
      const Surah(
        id: 97,
        name: "Al-Qadr",
        arabicName: "القدر",
        verseCount: 5,
      ),
      const Surah(
        id: 98,
        name: "Al-Bayyinah",
        arabicName: "البينة",
        verseCount: 8,
      ),
      const Surah(
        id: 99,
        name: "Az-Zalzalah",
        arabicName: "الزلزلة",
        verseCount: 8,
      ),
      const Surah(
        id: 100,
        name: "Al-Adiyat",
        arabicName: "العاديات",
        verseCount: 11,
      ),
      const Surah(
        id: 101,
        name: "Al-Qari'ah",
        arabicName: "القارعة",
        verseCount: 11,
      ),
      const Surah(
        id: 102,
        name: "At-Takathur",
        arabicName: "التكاثر",
        verseCount: 8,
      ),
      const Surah(
        id: 103,
        name: "Al-Asr",
        arabicName: "العصر",
        verseCount: 3,
      ),
      const Surah(
        id: 104,
        name: "Al-Humazah",
        arabicName: "الهمزة",
        verseCount: 9,
      ),
      const Surah(
        id: 105,
        name: "Al-Fil",
        arabicName: "الفيل",
        verseCount: 5,
      ),
      const Surah(
        id: 106,
        name: "Quraish",
        arabicName: "قريش",
        verseCount: 4,
      ),
      const Surah(
        id: 107,
        name: "Al-Ma'un",
        arabicName: "الماعون",
        verseCount: 7,
      ),
      const Surah(
        id: 108,
        name: "Al-Kawthar",
        arabicName: "الكوثر",
        verseCount: 3,
      ),
      const Surah(
        id: 109,
        name: "Al-Kafirun",
        arabicName: "الكافرون",
        verseCount: 6,
      ),
      const Surah(
        id: 110,
        name: "An-Nasr",
        arabicName: "النصر",
        verseCount: 3,
      ),
      const Surah(
        id: 111,
        name: "Al-Masad",
        arabicName: "المسد",
        verseCount: 5,
      ),
      const Surah(
        id: 112,
        name: "Al-Ikhlas",
        arabicName: "الإخلاص",
        verseCount: 4,
      ),
      const Surah(
        id: 113,
        name: "Al-Falaq",
        arabicName: "الفلق",
        verseCount: 5,
      ),
      const Surah(
        id: 114,
        name: "An-Nas",
        arabicName: "الناس",
        verseCount: 6,
      ),
    ];
  }

  /// Get a specific surah by ID
  static Surah getSurahById(int id) {
    if (id < 1 || id > 114) {
      throw ArgumentError.value(id, 'id', 'Surah id must be 1..114');
    }
    return getAllSurahs()[id - 1];
  }

  static bool isValidSurahId(int id) => id >= 1 && id <= 114;

  /// Largest verse-set size for a surah: the whole surah when it has
  /// 10 ayat or fewer, 5 ayat up to 50, otherwise 10.
  static int getRecommendedSetSize(int surahId) {
    final surah = getSurahById(surahId);
    if (surah.verseCount <= 10) return surah.verseCount;
    if (surah.verseCount <= 50) return 5;
    return 10;
  }

  /// The fixed verse sets of a surah (fresh state). Cached.
  static List<VerseSet> setsForSurah(int surahId) {
    _setsBySurah ??= {};
    return _setsBySurah!.putIfAbsent(surahId, () => _buildSets(surahId));
  }

  /// The surah is cut at every rubʿ al-ḥizb start inside it, so a rubʿ is
  /// always a union of whole sets; each piece is then split into equal
  /// parts no longer than [getRecommendedSetSize] (25 ayat → 9 + 8 + 8).
  static List<VerseSet> _buildSets(int surahId) {
    final surah = getSurahById(surahId);
    final setSize = getRecommendedSetSize(surahId);
    final cuts = [1, ...QuranDivisions.rubStartsIn(surahId).where((a) => a > 1)];
    final sets = <VerseSet>[];
    for (var i = 0; i < cuts.length; i++) {
      final from = cuts[i];
      final to = i + 1 < cuts.length ? cuts[i + 1] - 1 : surah.verseCount;
      final length = to - from + 1;
      final pieces = (length + setSize - 1) ~/ setSize;
      final base = length ~/ pieces;
      final longer = length % pieces; // the first [longer] pieces get one more ayah
      var start = from;
      for (var k = 0; k < pieces; k++) {
        final end = start + base + (k < longer ? 1 : 0) - 1;
        sets.add(VerseSet.fresh(surahId: surahId, startVerse: start, endVerse: end));
        start = end + 1;
      }
    }
    return sets;
  }

  /// Every verse set of the Quran in mushaf order (fresh state). Cached.
  static List<VerseSet> allSets() {
    return [for (final s in getAllSurahs()) ...setsForSurah(s.id)];
  }

  /// Look up a fresh set by its id, or `null` if the id is not a real set.
  static VerseSet? findSet(String id) {
    _setsById ??= {for (final set in allSets()) set.id: set};
    return _setsById![id];
  }

  /// Fresh sets fully contained in `[startVerse, endVerse]` of a surah.
  static List<VerseSet> setsInRange(int surahId, int startVerse, int endVerse) {
    return setsForSurah(surahId)
        .where((s) => s.startVerse >= startVerse && s.endVerse <= endVerse)
        .toList();
  }

  /// Ayat of `[startVerse, endVerse]` that lie inside [set].
  static int _overlap(VerseSet set, int startVerse, int endVerse) {
    final from = set.startVerse > startVerse ? set.startVerse : startVerse;
    final to = set.endVerse < endVerse ? set.endVerse : endVerse;
    return to >= from ? to - from + 1 : 0;
  }

  /// Carries stored set state over to the current division: a set whose id
  /// still exists is kept as it is; one from an older division (ids are
  /// `surah:start-end`) is copied onto every current set its range overlaps,
  /// the state with the largest overlap winning a contested set. Ids that
  /// are not a range of a real surah are dropped.
  static Map<String, VerseSet> remapToCurrentSets(Iterable<VerseSet> stored) {
    final result = <String, VerseSet>{};
    final claimed = <String, int>{};
    for (final s in stored) {
      if (findSet(s.id) != null) {
        result[s.id] = s;
        claimed[s.id] = s.verseCount;
        continue;
      }
      if (!isValidSurahId(s.surahId) || s.startVerse < 1 || s.endVerse < s.startVerse) continue;
      for (final fresh in setsForSurah(s.surahId)) {
        final overlap = _overlap(fresh, s.startVerse, s.endVerse);
        if (overlap == 0 || overlap < (claimed[fresh.id] ?? 0)) continue;
        result[fresh.id] = s.withIdentityOf(fresh);
        claimed[fresh.id] = overlap;
      }
    }
    return result;
  }

  /// Snaps an arbitrary range onto set boundaries (expanding outwards).
  static ({int start, int end}) snapRange(int surahId, int startVerse, int endVerse) {
    final sets = setsForSurah(surahId);
    var start = sets.first.startVerse;
    var end = sets.last.endVerse;
    for (final s in sets) {
      if (s.startVerse <= startVerse && startVerse <= s.endVerse) start = s.startVerse;
      if (s.startVerse <= endVerse && endVerse <= s.endVerse) end = s.endVerse;
    }
    if (end < start) end = start;
    return (start: start, end: end);
  }
}
