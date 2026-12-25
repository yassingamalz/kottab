import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/memorization_order.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/services/milestones.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// docs/08 § 8.14: the station at the end of a surah, stopping new material,
/// repeating surahs whole.
void main() {
  late DateTime now;
  late AppStore store;

  Future<AppStore> loaded() async {
    final s = AppStore(clock: () => now);
    await s.load();
    return s;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 9, 13, 9);
    store = await loaded();
  });

  Future<void> record(String id, {double quality = .9}) {
    now = now.add(const Duration(minutes: 1));
    final [surah, start, end] = [for (final n in id.split(RegExp('[:-]'))) int.parse(n)];
    return store.recordSession(
        surahId: surah, startVerse: start, endVerse: end, type: SessionType.newMemorization, quality: quality);
  }

  Future<void> nextDay([int days = 1]) async {
    now = DateTime(now.year, now.month, now.day + days, 9);
    await store.refreshIfDayChanged();
  }

  /// Al-Baqarah known but for its end, which is recorded now.
  Future<void> finishBaqarah() async {
    await store.applyPriorKnowledge({1: 7, 2: 277});
    await record('2:278-286');
  }

  group('the station', () {
    test('waits for the last set of a surah, and survives a restart', () async {
      await store.applyPriorKnowledge({1: 7, 2: 271});
      await record('2:272-277');
      expect(store.pendingStation, isNull);
      await record('2:278-286');
      expect(store.pendingStation, 2);
      expect(store.stationMilestone(2).text, 'أتممت سورة البقرة');
      store = await loaded();
      expect(store.pendingStation, 2);
      await store.closeStation();
      store = await loaded();
      expect(store.pendingStation, isNull);
      await nextDay();
      await record('2:278-286');
      expect(store.pendingStation, isNull, reason: 'a review finishes nothing');
    });

    test('closing it goes on as planned', () async {
      await finishBaqarah();
      await store.closeStation();
      await nextDay();
      expect(store.todayPlan.newTasks.single.surahId, 3);
    });

    test('not when set to go on', () async {
      await store.updateSettings((s) => s.copyWith(askAfterSurah: false));
      await finishBaqarah();
      expect(store.pendingStation, isNull);
    });

    test('at most one a day', () async {
      await finishBaqarah();
      await store.closeStation();
      await store.applyPriorKnowledge({1: 7, 2: 277, 36: 70});
      final left = [for (final s in store.surahById(36).verseSets) if (!s.isStarted) s.id];
      expect(left, isNotEmpty);
      for (final id in left) {
        await record(id);
      }
      expect(store.surahById(36).verseSets.every((s) => s.isStarted), isTrue);
      expect(store.pendingStation, isNull);
    });

    test('short surahs pass without one; the end of the chosen part has it', () async {
      await record('1:1-7');
      expect(store.pendingStation, isNull, reason: 'Al-Fatiha on the first day');
      await nextDay();
      await store.setNewOrder(const MemorizationOrder(kind: OrderKind.ammaFirst));
      await store.applyPriorKnowledge({
        for (var s = 78; s <= 114; s++)
          if (s != 113 && s != 114) s: QuranData.getSurahById(s).verseCount,
      });
      await record('114:1-6');
      expect(store.pendingStation, isNull);
      await record('113:1-5');
      expect(store.pendingStation, 113);
      expect(store.stationMilestone(113).kind, MilestoneKind.juz);
    });

    test('the end of the Quran', () async {
      await store.applyPriorKnowledge({
        for (var s = 1; s <= 113; s++) s: QuranData.getSurahById(s).verseCount,
      });
      await record('114:1-6');
      expect(store.pendingStation, 114);
      expect(store.stationMilestone(114).kind, MilestoneKind.quran);
    });
  });

  group('new material stopped', () {
    test('until the user resumes, reviews going on', () async {
      await finishBaqarah();
      await store.pauseNew();
      expect(store.forecast, isNull);
      for (var i = 0; i < 10; i++) {
        await nextDay();
        expect(store.todayPlan.newTasks, isEmpty);
        expect(store.todayPlan.recentTasks, isNotEmpty);
        expect(store.weekPlan.expand((d) => d.newTasks), isEmpty);
      }
      store = await loaded();
      expect(store.settings.newPaused, isTrue);
      await store.resumeNew();
      expect(store.todayPlan.newTasks.single.surahId, 3);
    });

    test('what was recorded today stays in the plan', () async {
      await finishBaqarah();
      await store.pauseNew(repeat: [2]);
      expect(store.todayPlan.newTasks.single.done, isTrue);
      expect(store.priorKnowledge.repeatQueue, hasLength(QuranData.setsForSurah(2).length));
    });

    test('a surah repeated whole: begins tomorrow, one group a day, each set once, then stays stopped', () async {
      await finishBaqarah();
      final before = [for (final t in store.todayPlan.recentTasks) t.id];
      await store.pauseNew(repeat: [2]);
      expect([for (final t in store.todayPlan.recentTasks) t.id], before, reason: 'today is not made longer');
      final days = store.repeatLeft.days;
      final reviewed = <String, int>{};
      var used = 0;
      while (store.priorKnowledge.isRepeating && used < 60) {
        await nextDay();
        if (!store.priorKnowledge.isRepeating) break;
        used++;
        final queue = store.priorKnowledge.repeatQueue.toSet();
        expect(store.todayPlan.newTasks, isEmpty);
        for (final t in store.todayPlan.recentTasks) {
          for (final s in t.sets) {
            if (queue.contains(s.id)) reviewed[s.id] = (reviewed[s.id] ?? 0) + 1;
          }
          for (final s in t.sets) {
            await record(s.id);
          }
        }
      }
      expect(reviewed.keys.toSet(), {for (final s in QuranData.setsForSurah(2)) s.id});
      expect(reviewed.values.toSet(), {1});
      expect(used, days, reason: 'as many days as were announced');
      expect(store.settings.newPaused, isTrue);
      expect(store.todayPlan.newTasks, isEmpty);
      expect(store.repeatLeft.surahs, isEmpty);
      await store.resumeNew();
      expect(store.todayPlan.newTasks.single.surahId, 3);
    });

    test('begins today when nothing is recorded yet', () async {
      await store.applyPriorKnowledge({1: 7, 2: 277});
      await store.pauseNew(repeat: [1]);
      expect(store.todayPlan.recentTasks.expand((t) => t.sets).map((s) => s.id), contains('1:1-7'));
    });

    test('a repeat takes a spaced-repetition step, a set in the window does not', () async {
      await store.applyPriorKnowledge({1: 7, 2: 277});
      await store.pauseNew(repeat: [2]);
      final before = store.setById('2:1-9').nextReviewAt!;
      await record('2:1-9');
      expect(store.setById('2:1-9').nextReviewAt!.isAfter(before), isTrue);
      expect(store.laneFor(store.setById('2:1-9')), SessionType.recentReview);
      final near = store.setById('2:272-277').nextReviewAt;
      await record('2:272-277');
      expect(store.setById('2:272-277').nextReviewAt, near);
    });

    test('resuming early drops the rest of the repeat and loses nothing', () async {
      await finishBaqarah();
      final started = store.allSets.where((s) => s.isStarted).length;
      await store.pauseNew(repeat: [2]);
      await nextDay(2);
      await store.resumeNew();
      expect(store.priorKnowledge.isRepeating, isFalse);
      expect(store.allSets.where((s) => s.isStarted).length, started);
      expect(store.todayPlan.newTasks.single.surahId, 3);
    });

    test('correcting what was known keeps the repeat of other surahs', () async {
      await finishBaqarah();
      await store.pauseNew(repeat: [2]);
      await store.applyPriorKnowledge({1: 7, 2: 277, 114: 6});
      expect(store.priorKnowledge.repeatQueue, contains('2:1-9'));
    });
  });

  group('storage', () {
    test('settings and backups from before have the defaults', () {
      final old = const AppSettings().toJson()
        ..removeWhere((k, _) => ['newPaused', 'askAfterSurah', 'stationSurah', 'stationShownOn'].contains(k));
      final read = AppSettings.fromJson(old);
      expect(read.newPaused, isFalse);
      expect(read.askAfterSurah, isTrue);
      expect(read.stationSurah, isNull);
      expect(read.stationShownOn, isNull);
    });

    test('unreadable values fall back', () {
      final read = AppSettings.fromJson(
          {...const AppSettings().toJson(), 'newPaused': 'x', 'askAfterSurah': 3, 'stationSurah': 200, 'stationShownOn': 5});
      expect(read.newPaused, isFalse);
      expect(read.askAfterSurah, isTrue);
      expect(read.stationSurah, isNull);
      expect(read.stationShownOn, isNull);
    });

    test('a backup carries the pause, the repeat and the station', () async {
      await finishBaqarah();
      await store.pauseNew(repeat: [2]);
      final json = store.exportJson();
      await store.resetAll();
      expect(store.settings.newPaused, isFalse);
      expect(store.priorKnowledge.isRepeating, isFalse);
      await store.importJson(json);
      expect(store.settings.newPaused, isTrue);
      expect(store.pendingStation, 2);
      expect(store.priorKnowledge.repeatQueue, isNotEmpty);
      expect(store.priorKnowledge.repeatQueuedAt, DateTime(2026, 9, 14));
    });
  });
}
