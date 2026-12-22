import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/app_repository.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/data/quran_text.dart';
import 'package:kottab/models/mistake.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/services/mistake_wording.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Marking recitation mistakes and following them until they are corrected
/// (docs/07 § 7.8).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final text = QuranText.parse(File(QuranText.asset).readAsStringSync());
  late DateTime now;
  late AppStore store;

  // The tāʾ of the third word of 1:7.
  const letter = MistakeSpot(1, 7, 3, 5);

  Future<AppStore> open() async {
    final s = AppStore(clock: () => now);
    await s.load();
    return s;
  }

  /// Day 1 is Sunday 13 September 2026.
  void day(int n) => now = DateTime(2026, 9, 12 + n, 9);
  Mistake at(MistakeSpot spot, MistakeKind kind) => store.mistakes.singleWhere((m) => m.isAt(spot, kind));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    day(1);
    store = await open();
  });

  group('the life of a mistake', () {
    test('two mistakes on one letter, each on its own way', () async {
      Mistake vowel() => at(letter, MistakeKind.damma);
      Mistake sifa() => at(letter, MistakeKind.sifa);
      int count() => store.openMistakesIn(1, 1, 7);

      await store.markMistake(letter, MistakeKind.damma);
      await store.markMistake(letter, MistakeKind.sifa);
      expect((vowel().state, sifa().state, count()), (MistakeState.fresh, MistakeState.fresh, 2));

      day(3);
      await store.answerMistake(vowel(), false);
      await store.answerMistake(sifa(), true);
      expect((vowel().state, sifa().state, count()), (MistakeState.improving, MistakeState.repeating, 2));

      day(5);
      await store.answerMistakesCorrect([vowel(), sifa()]);
      expect((vowel().clean, sifa().clean, sifa().state), (2, 1, MistakeState.improving));

      day(8);
      await store.answerMistakesCorrect([vowel(), sifa()]);
      expect((vowel().state, sifa().state, count()), (MistakeState.corrected, MistakeState.improving, 1));

      day(12);
      expect(vowel().isDueOn(now), isFalse, reason: 'a corrected mistake is not asked about');
      await store.answerMistake(sifa(), false);
      expect((sifa().state, count()), (MistakeState.corrected, 0));

      day(40);
      await store.markMistake(letter, MistakeKind.sifa);
      expect((sifa().state, sifa().times, count()), (MistakeState.repeating, 3, 1));
      expect(store.mistakes, hasLength(2));
    });

    test('a day counts once, whatever is tapped on it', () async {
      await store.markMistake(letter, MistakeKind.makhraj);
      await store.markMistake(letter, MistakeKind.makhraj);
      expect(at(letter, MistakeKind.makhraj).times, 1);
      expect(at(letter, MistakeKind.makhraj).isDueOn(now), isFalse, reason: 'marked today: nothing to ask yet');
      day(2);
      for (var i = 0; i < 3; i++) {
        now = now.add(const Duration(hours: 1));
        await store.answerMistake(at(letter, MistakeKind.makhraj), false);
      }
      expect(at(letter, MistakeKind.makhraj).clean, 1);
      await store.answerMistake(at(letter, MistakeKind.makhraj), true);
      expect(at(letter, MistakeKind.makhraj).state, MistakeState.repeating, reason: 'the last answer of the day');
    });

    test('taking a mark back: a new mistake goes, an earlier one keeps its history', () async {
      await store.markMistake(letter, MistakeKind.damma);
      await store.markMistake(letter, MistakeKind.damma, happened: false);
      expect(store.mistakes, isEmpty);

      await store.markMistake(letter, MistakeKind.damma);
      day(2);
      await store.markMistake(letter, MistakeKind.damma);
      expect(at(letter, MistakeKind.damma).times, 2);
      await store.markMistake(letter, MistakeKind.damma, happened: false);
      expect(at(letter, MistakeKind.damma).times, 1);
      expect(at(letter, MistakeKind.damma).isDueOn(now), isTrue);
    });

    test('an answer can be changed on the day that corrected the mistake', () async {
      await store.markMistake(letter, MistakeKind.madd);
      for (final d in [2, 3, 4]) {
        day(d);
        await store.answerMistake(at(letter, MistakeKind.madd), false);
      }
      final m = at(letter, MistakeKind.madd);
      expect((m.state, m.isDueOn(now)), (MistakeState.corrected, true));
      await store.answerMistake(m, null);
      expect(at(letter, MistakeKind.madd).state, MistakeState.improving);
    });

    test('days are calendar days across a clock change', () async {
      now = DateTime(2026, 10, 24, 23, 50);
      await store.markMistake(letter, MistakeKind.madd);
      now = DateTime(2026, 10, 25, 0, 10);
      expect(at(letter, MistakeKind.madd).isDueOn(now), isTrue);
      await store.answerMistake(at(letter, MistakeKind.madd), false);
      now = DateTime(2026, 10, 26, 0, 10);
      await store.answerMistake(at(letter, MistakeKind.madd), false);
      expect(at(letter, MistakeKind.madd).clean, 2);
    });
  });

  group('parts and replaced words', () {
    test('a forgotten part is one mistake, whichever end is named first', () async {
      final part = MistakeSpot.part(2, (3, 2), (2, 4));
      expect(part, MistakeSpot.part(2, (2, 4), (3, 2)));
      await store.markMistake(part, MistakeKind.forgot);
      expect(store.mistakes, hasLength(1));
      expect([for (var w = 1; w <= 7; w++) if (part.coversWord(2, w)) w], [4, 5, 6, 7]);
      expect([for (var w = 1; w <= 8; w++) if (part.coversWord(3, w)) w], [1, 2]);
      final words = text.wordsBetween(2, 2, 4, 3, 2).length;
      expect(words, text.ayah(2, 2).words.length - 3 + 2);
      expect(MistakeWording.title(store.mistakes.single, text), 'جزء منسي (٦ كلمات)');
      expect(MistakeWording.place(part), 'البقرة، الآيات ٢-٣');
      // Found from either ayah.
      expect(store.openMistakesIn(2, 3, 3), 1);
      expect(store.openMistakesIn(2, 1, 1), 0);
    });

    test('what was said instead of a word is kept and shown', () async {
      const spot = MistakeSpot(1, 7, 6);
      await store.markMistake(spot, MistakeKind.replaced);
      expect(MistakeWording.title(store.mistakes.single, text), 'كلمة بدل كلمة');
      await store.markMistake(spot, MistakeKind.replaced, note: 'الضالين');
      expect(MistakeWording.title(store.mistakes.single, text), 'قرأتها «الضالين»');
      day(2);
      await store.markMistake(spot, MistakeKind.replaced);
      expect(store.mistakes.single.note, 'الضالين');
    });

    test('a whole ayah and free words', () async {
      await store.markMistake(const MistakeSpot(1, 6), MistakeKind.forgot);
      await store.markMistake(const MistakeSpot(1, 5, 1), MistakeKind.note, note: 'وقفت طويلًا');
      expect([for (final m in store.mistakesIn(1, 1, 7)) MistakeWording.title(m, text)],
          ['وقفت طويلًا', 'آية منسية']);
    });
  });

  group('storage', () {
    Future<void> markAll() async {
      await store.markMistake(letter, MistakeKind.damma);
      await store.markMistake(const MistakeSpot(1, 6), MistakeKind.forgot);
      await store.markMistake(MistakeSpot.part(2, (2, 4), (3, 2)), MistakeKind.forgot);
      await store.markMistake(const MistakeSpot(1, 7, 6), MistakeKind.replaced, note: 'الضالين');
      day(2);
      await store.answerMistake(at(letter, MistakeKind.damma), false);
    }

    String dump(AppStore s) => jsonEncode([for (final m in s.mistakes) m.toJson()]);

    test('kept across a restart, a backup and a restore on another phone', () async {
      await markAll();
      expect(dump(await open()), dump(store));
      final backup = jsonDecode(jsonEncode(store.exportJson())) as Map<String, dynamic>;
      SharedPreferences.setMockInitialValues({});
      final other = await open();
      await other.importJson(backup);
      expect(dump(other), dump(store));
      expect(dump(await open()), dump(store));
    });

    test('a backup from before this feature brings none, a reset removes them', () async {
      await markAll();
      final old = store.exportJson()..remove('mistakes');
      await store.importJson(old);
      expect(store.mistakes, isEmpty);
      await markAll();
      await store.resetAll();
      expect(store.mistakes, isEmpty);
      expect((await open()).mistakes, isEmpty);
    });

    test('a damaged mistake stops the start instead of being lost', () async {
      await markAll();
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(AppRepository.keyMistakes)!;
      await prefs.setString(AppRepository.keyMistakes, raw.replaceFirst('2026-09-13x', '2026-09-13?'));
      final damaged = await open();
      expect(damaged.loadError, isA<UnreadableDataException>());
      await damaged.load(acceptUnreadable: true);
      expect(damaged.mistakes, hasLength(3));
      expect(damaged.unreadableCopies, contains(AppRepository.keyMistakes));
    });

    test('a kind written by a newer version is kept', () {
      final json = {'surah': 1, 'ayah': 2, 'word': 1, 'kind': 'whatever', 'history': ['2026-09-13x']};
      final m = Mistake.fromJson(json);
      expect(m.toJson(), json);
      expect(MistakeWording.title(m, text), 'خطأ');
    });
  });

  test('mistakes change neither the plan nor what is memorized', () async {
    String state() => jsonEncode(store.exportJson()..remove('mistakes')..remove('exportedAt')) +
        [for (final p in store.weekPlan) for (final t in p.allTasks) '${t.id}${t.lane}${t.done}'].join();
    await store.recordSession(
        surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: 0.8);
    final before = state();
    for (final k in MistakeKind.values) {
      await store.markMistake(letter, k);
    }
    expect(state(), before);
  });

  group('suggestions for a letter', () {
    List<MistakeKind> of(int s, int a, int w, int l) => MistakeWording.suggestions(text.ayah(s, a), w, l);

    test('follow the written signs', () {
      expect(of(1, 7, 3, 5).take(3), [MistakeKind.damma, MistakeKind.kasra, MistakeKind.sukun]);
      expect(MistakeWording.kindLabel(MistakeKind.damma, letter: QuranText.letters(text.word(1, 7, 3)!)[4]),
          'ضمّة بدل الفتحة');
      expect(MistakeWording.letterName(text.word(1, 7, 3)!, 5), 'التاء');
      // أَنْعَمْتَ: nūn with sukūn before ʿayn.
      expect(of(1, 7, 3, 2), contains(MistakeKind.izhar));
      // قُلْ أَعُوذُ (113:1): qāf is heavy; ٱلْفَلَقِ has no sukūn on its qāf.
      expect(of(113, 1, 1, 1), contains(MistakeKind.tafkheem));
      // مِن شَرِّ (113:2): a bare nūn before shīn.
      expect(of(113, 2, 1, 2), contains(MistakeKind.ikhfa));
      // أَحَدٌ (112:1): the qalqala letter carries a tanwīn at the end of the ayah.
      expect(of(112, 1, 4, 3), containsAll([MistakeKind.tanween, MistakeKind.idgham, MistakeKind.ikhfa]));
      // حَبْلٌ مِّن مَّسَدٍۭ (111:5): bāʾ with sukūn, tanwīn into mīm.
      expect(of(111, 5, 3, 2), contains(MistakeKind.qalqala));
      expect(of(111, 5, 3, 3), contains(MistakeKind.idgham));
    });

    test('exist for every letter of the Quran, and every letter has a name', () {
      final unnamed = <String>{};
      for (final s in QuranData.getAllSurahs()) {
        for (var a = 1; a <= s.verseCount; a++) {
          final ayah = text.ayah(s.id, a);
          for (var w = 1; w <= ayah.words.length; w++) {
            final letters = QuranText.letters(ayah.words[w - 1]);
            for (var l = 1; l <= letters.length; l++) {
              final kinds = MistakeWording.suggestions(ayah, w, l);
              expect(kinds.toSet(), hasLength(kinds.length));
              expect(kinds, isNot(contains(MistakeWording.vowelOf(letters[l - 1]))));
              if (kinds.isEmpty && letters[l - 1][0] != 'ٱ') unnamed.add('none for ${letters[l - 1]}');
              if (MistakeWording.letterName(ayah.words[w - 1], l) == letters[l - 1]) unnamed.add(letters[l - 1]);
            }
          }
        }
      }
      expect(unnamed, isEmpty);
    });
  });
}
