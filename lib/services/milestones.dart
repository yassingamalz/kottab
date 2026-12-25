import 'package:kottab/data/quran_data.dart';
import 'package:kottab/data/quran_divisions.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/utils/arabic_numbers.dart';

/// What can be completed, the greatest first.
enum MilestoneKind { quran, juz, surah, hizb, halfSurah, rub }

/// A point reached on the way: every set of a unit has been memorized once.
class Milestone {
  final MilestoneKind kind;

  /// The juz, surah, ḥizb or rubʿ.
  final int number;

  const Milestone(this.kind, this.number);

  /// «أتممت سورة الناس».
  String get text {
    String surah() => QuranData.getSurahById(number).arabicName;
    final n = ArabicNumbers.toArabicDigits(number);
    return switch (kind) {
      MilestoneKind.quran => 'أتممت القرآن كله',
      MilestoneKind.juz => number == 30 ? 'أتممت جزء عمّ' : 'أتممت الجزء $n',
      MilestoneKind.surah => 'أتممت سورة ${surah()}',
      MilestoneKind.hizb => 'أتممت الحزب $n',
      MilestoneKind.halfSurah => 'بلغت نصف سورة ${surah()}',
      MilestoneKind.rub => 'أتممت ربع حزب',
    };
  }

  /// Half a surah is a point worth naming only in a long one.
  static const int longSurah = 100;

  /// What the sets [fresh] (just started) completed, the greatest first.
  /// [allSets] in muṣḥaf order, with the state they have now.
  static List<Milestone> reached(List<VerseSet> allSets, Set<String> fresh) {
    if (fresh.isEmpty) return const [];
    final result = <Milestone>[];
    void units(MilestoneKind kind, int Function(VerseSet s) unitOf) {
      final touched = <int>{};
      final open = <int>{};
      for (final s in allSets) {
        final unit = unitOf(s);
        if (!s.isStarted) open.add(unit);
        if (fresh.contains(s.id)) touched.add(unit);
      }
      result.addAll([for (final u in touched) if (!open.contains(u)) Milestone(kind, u)]);
    }

    units(MilestoneKind.quran, (_) => 0);
    units(MilestoneKind.juz, (s) => QuranDivisions.juzOf(s.surahId, s.startVerse));
    units(MilestoneKind.surah, (s) => s.surahId);
    units(MilestoneKind.hizb, (s) => QuranDivisions.hizbOf(s.surahId, s.startVerse));
    for (final surah in {for (final s in allSets) if (fresh.contains(s.id)) s.surahId}) {
      final total = QuranData.getSurahById(surah).verseCount;
      if (total < longSurah) continue;
      var now = 0, before = 0;
      for (final s in allSets) {
        if (s.surahId != surah || !s.isStarted) continue;
        now += s.verseCount;
        if (!fresh.contains(s.id)) before += s.verseCount;
      }
      if (before * 2 < total && now * 2 >= total && now < total) {
        result.add(Milestone(MilestoneKind.halfSurah, surah));
      }
    }
    units(MilestoneKind.rub, (s) => QuranDivisions.rubOf(s.surahId, s.startVerse));
    return result;
  }
}
