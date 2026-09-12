import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/data/quran_divisions.dart';
import 'package:kottab/models/verse_set_model.dart';

void main() {
  test('887 sets cover the Quran exactly, in mushaf order, without gaps', () {
    final sets = QuranData.allSets();
    expect(sets.length, 887);
    expect(sets.fold<int>(0, (n, s) => n + s.verseCount), QuranDivisions.totalVerses);
    for (final surah in QuranData.getAllSurahs()) {
      final own = QuranData.setsForSurah(surah.id);
      expect(own.first.startVerse, 1);
      expect(own.last.endVerse, surah.verseCount);
      for (var i = 1; i < own.length; i++) {
        expect(own[i].startVerse, own[i - 1].endVerse + 1, reason: '${surah.id}: contiguous');
      }
      expect(own.every((s) => s.id == VerseSet.makeId(surah.id, s.startVerse, s.endVerse)), isTrue);
    }
  });

  test('every rubʿ al-ḥizb starts on a set boundary', () {
    for (final (surah, ayah) in QuranDivisions.rubStarts) {
      expect(
        QuranData.setsForSurah(surah).any((s) => s.startVerse == ayah),
        isTrue,
        reason: 'rubʿ start $surah:$ayah must open a set',
      );
    }
    // Hence a rubʿ is always a union of whole sets and a session over it
    // snaps to itself.
    expect(QuranData.snapRange(2, 1, 25), (start: 1, end: 25));
    expect(QuranData.snapRange(2, 26, 43), (start: 26, end: 43));
  });

  test('a rubʿ segment is split into equal pieces no longer than the set size', () {
    // Al-Baqarah: 10-ayah sets; rubʿ 1 covers 1–25, rubʿ 2 covers 26–43.
    expect(QuranData.setsForSurah(2).take(7).map((s) => s.id),
        ['2:1-9', '2:10-17', '2:18-25', '2:26-34', '2:35-43', '2:44-51', '2:52-59']);
    expect(QuranData.setsForSurah(2).length, 36);
    // Al-ʿĀdiyāt (11 ayat, 5-ayah sets): a rubʿ starts at ayah 9.
    expect(QuranData.setsForSurah(100).map((s) => s.id), ['100:1-4', '100:5-8', '100:9-11']);
    // Al-Muzzammil: the rubʿ that starts at its last (very long) ayah is one set.
    expect(QuranData.setsForSurah(73).last.id, '73:20-20');
    // Short surahs stay whole; mid-length surahs keep their 5-ayah pieces.
    expect(QuranData.setsForSurah(1).single.id, '1:1-7');
    expect(QuranData.setsForSurah(67).map((s) => s.verseCount).toSet(), {5});
    for (final surah in QuranData.getAllSurahs()) {
      final size = QuranData.getRecommendedSetSize(surah.id);
      for (final s in QuranData.setsForSurah(surah.id)) {
        expect(s.verseCount, lessThanOrEqualTo(size), reason: s.id);
      }
    }
    // No 1-ayah leftovers apart from the rubʿ that is one ayah.
    expect(QuranData.allSets().where((s) => s.verseCount == 1).map((s) => s.id), ['73:20-20']);
  });

  group('remapToCurrentSets', () {
    VerseSet old(String id, MemorizationStatus status) {
      final m = RegExp(r'^(\d+):(\d+)-(\d+)$').firstMatch(id)!;
      return VerseSet.fresh(
        surahId: int.parse(m[1]!),
        startVerse: int.parse(m[2]!),
        endVerse: int.parse(m[3]!),
      ).copyWith(status: status, startedAt: DateTime(2026, 9, 1), successStreak: 2);
    }

    test('current ids are kept as they are', () {
      final kept = QuranData.remapToCurrentSets([old('2:10-17', MemorizationStatus.inProgress)]);
      expect(kept.keys, ['2:10-17']);
      expect(kept['2:10-17']!.successStreak, 2);
    });

    test('a set of the old 10-ayah division lands on every set it overlaps', () {
      // 2:21-30 (old) overlaps 2:18-25 by 5 and 2:26-34 by 5.
      final sets = QuranData.remapToCurrentSets([old('2:21-30', MemorizationStatus.memorized)]);
      expect(sets.keys.toList()..sort(), ['2:18-25', '2:26-34']);
      expect(sets['2:18-25']!.isMemorized, isTrue);
      expect(sets['2:18-25']!.startedAt, DateTime(2026, 9, 1));
      expect(sets['2:18-25']!.surahId, 2);
      expect(sets['2:18-25']!.startVerse, 18);
    });

    test('the state with the largest overlap wins a contested set', () {
      final sets = QuranData.remapToCurrentSets([
        old('2:11-20', MemorizationStatus.inProgress), // overlaps 2:18-25 by 3
        old('2:21-30', MemorizationStatus.memorized), // by 5
        old('2:31-40', MemorizationStatus.inProgress), // overlaps 2:26-34 by 4, 2:35-43 by 6
      ]);
      expect(sets['2:10-17']!.status, MemorizationStatus.inProgress);
      expect(sets['2:18-25']!.status, MemorizationStatus.memorized);
      expect(sets['2:26-34']!.status, MemorizationStatus.memorized);
      expect(sets['2:35-43']!.status, MemorizationStatus.inProgress);
    });

    test('ids that are not a real range are dropped', () {
      final sets = QuranData.remapToCurrentSets([
        VerseSet.fresh(surahId: 115, startVerse: 1, endVerse: 5),
        VerseSet.fresh(surahId: 1, startVerse: 5, endVerse: 3),
      ]);
      expect(sets, isEmpty);
    });
  });
}
