import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/data/quran_divisions.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/memorization_order.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/services/memorization_rules.dart';
import 'package:kottab/services/prior_knowledge_service.dart';
import 'package:kottab/services/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

const orders = [
  MemorizationOrder(kind: OrderKind.baqarahThenAmma),
  MemorizationOrder(kind: OrderKind.ammaFirst),
  MemorizationOrder(kind: OrderKind.ammaFirst, ammaFromNas: false),
  MemorizationOrder(kind: OrderKind.fromPlace, startSurah: 2, startAyah: 142),
  MemorizationOrder(kind: OrderKind.surahs, surahs: [67, 36, 18]),
  MemorizationOrder(kind: OrderKind.ammaFirst, finishFirst: 2),
];

void main() {
  final day = DateTime(2026, 9, 1);

  List<String> firsts(MemorizationOrder order, int n) =>
      order.apply(QuranData.allSets()).take(n).map((s) => s.id).toList();

  /// The new portions of the coming days, each recorded as planned.
  List<List<VerseSet>> portions(AppSettings settings, {List<VerseSet>? from, int days = 400}) {
    var sets = from ?? QuranData.allSets();
    final result = <List<VerseSet>>[];
    for (var i = 0; i < days; i++) {
      final at = MemorizationRules.addDays(day, i);
      final portion = [
        for (final t in Scheduler.buildPlan(day: at, allSets: sets, settings: settings).newTasks) ...t.sets,
      ];
      if (portion.isEmpty) break;
      result.add(portion);
      final ids = {for (final s in portion) s.id};
      sets = [
        for (final s in sets)
          ids.contains(s.id)
              ? MemorizationRules.applySession(s,
                  at: at.add(const Duration(hours: 9)), quality: 0.8, asOldReview: false, oldReviewCycleDays: 5)
              : s,
      ];
    }
    return result;
  }

  group('the sequence', () {
    test('holds every set once, and the ayat of a surah go up', () {
      for (final order in orders) {
        final all = order.apply(QuranData.allSets());
        expect(all.length, 887);
        expect({for (final s in all) s.id}.length, 887);
        if (order.kind == OrderKind.fromPlace) continue; // goes round from its place
        final last = <int, int>{};
        for (final s in all) {
          expect(s.startVerse, greaterThan(last[s.surahId] ?? 0), reason: '${order.kind} ${s.id}');
          last[s.surahId] = s.endVerse;
        }
      }
    });

    test('starts where the user asked', () {
      expect(firsts(MemorizationOrder.mushaf, 2), ['1:1-7', '2:1-9']);
      expect(firsts(orders[1], 3), ['114:1-6', '113:1-5', '112:1-4']);
      expect(firsts(orders[2], 1).single, startsWith('78:1-'));
      final amma = orders[0].apply(QuranData.allSets()).where((s) => s.surahId != 2);
      expect(amma.first.surahId, 114, reason: 'Al-Baqarah, then the thirtieth juz');
      expect(amma.skipWhile((s) => s.surahId >= 78).first.surahId, 1, reason: 'then the rest, from its start');
      expect(firsts(orders[4], 1).single, startsWith('67:1-'));
      expect(firsts(orders[5], 1), ['2:1-9'], reason: 'the surah to finish comes first');
    });

    test('a place inside a set starts at that set, and what is before it comes last', () {
      const order = MemorizationOrder(kind: OrderKind.fromPlace, startSurah: 2, startAyah: 145);
      final all = order.apply(QuranData.allSets());
      expect(all.first.surahId, 2);
      expect(all.first.startVerse, lessThanOrEqualTo(145));
      expect(all.first.endVerse, greaterThanOrEqualTo(145));
      expect(all.last.endVerse, all.first.startVerse - 1);
    });
  });

  group('the plan', () {
    test('takes the sets of the order, every one of them, at both paces', () {
      for (final order in orders) {
        for (final s in [
          AppSettings(dailyVerseTarget: 30, newOrder: order),
          AppSettings(paceUnit: PaceUnit.rub, rubPerDay: 4, newOrder: order),
        ]) {
          final taken = [for (final p in portions(s, days: 900)) ...p];
          expect(taken.map((v) => v.id), order.apply(QuranData.allSets()).map((v) => v.id),
              reason: '${order.kind} ${s.paceUnit}');
        }
      }
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('mushaf order cuts at the markers exactly as before', () {
      for (final rubs in [1, 3]) {
        const order = MemorizationOrder.mushaf;
        final all = QuranData.allSets();
        for (var i = 0; i < all.length; i += 13) {
          final start = QuranDivisions.globalIndex(all[i].surahId, all[i].startVerse);
          final marker = start + QuranDivisions.versesToRubEnd(all[i].surahId, all[i].startVerse, rubs);
          expect(
            Scheduler.nextNewSetsToMarker(all, all[i], rubs, order: order).map((s) => s.id),
            [
              for (final s in all)
                if (QuranDivisions.globalIndex(s.surahId, s.startVerse) >= start &&
                    QuranDivisions.globalIndex(s.surahId, s.endVerse) < marker)
                  s.id,
            ],
          );
        }
      }
    });

    test('a quarter a day through the thirtieth juz backwards never cuts a short surah', () {
      final days = portions(const AppSettings(paceUnit: PaceUnit.rub, newOrder: MemorizationOrder(kind: OrderKind.ammaFirst)));
      final amma = days.takeWhile((p) => p.first.surahId >= 78).toList();
      expect(amma.length, 8, reason: 'eight quarters');
      for (final surah in [for (var s = 78; s <= 114; s++) s]) {
        if (QuranData.getSurahById(surah).verseCount > 30) continue;
        expect(amma.where((p) => p.any((s) => s.surahId == surah)).length, 1, reason: 'surah $surah');
      }
    });

    test('lists the tasks of a day in the order they are memorized', () {
      const s = AppSettings(dailyVerseTarget: 15, newOrder: MemorizationOrder(kind: OrderKind.ammaFirst));
      final plan = Scheduler.buildPlan(day: day, allSets: QuranData.allSets(), settings: s);
      expect(plan.newTasks.map((t) => t.surahId), [114, 113, 112]);
    });

    test('changes only the new lane', () {
      var sets = QuranData.allSets();
      for (final (i, id) in ['1:1-7', '2:1-9', '2:10-17', '2:18-25', '2:26-34'].indexed) {
        sets = [
          for (final s in sets)
            s.id == id
                ? MemorizationRules.applySession(s,
                    at: MemorizationRules.addDays(day, i - 12), quality: 0.8, asOldReview: false, oldReviewCycleDays: 5)
                : s,
        ];
      }
      const base = AppSettings();
      final before = Scheduler.buildPlan(day: day, allSets: sets, settings: base);
      for (final order in orders) {
        final after = Scheduler.buildPlan(day: day, allSets: sets, settings: base.copyWith(newOrder: order));
        expect(after.recentTasks.map((t) => t.id), before.recentTasks.map((t) => t.id));
        expect(after.oldTasks.map((t) => t.id), before.oldTasks.map((t) => t.id));
      }
    });
  });

  test('prior knowledge: the start and the first recent reviews follow the order', () {
    final result = PriorKnowledgeService.apply(
      allSets: QuranData.allSets(),
      knownUpTo: {114: 6, 113: 5, 112: 4, 2: 25},
      settings: const AppSettings(newOrder: MemorizationOrder(kind: OrderKind.ammaFirst)),
      now: day,
    );
    expect(result.startingSet!.surahId, 111);
    expect(result.windowSeedIds, ['112:1-4', '113:1-5', '114:1-6']);
    expect(result.sets.firstWhere((s) => s.id == '2:1-9').nextReviewAt, isNotNull, reason: 'the rest is spread');
  });

  group('stored', () {
    test('every order comes back as it was', () {
      for (final o in [
        ...orders,
        orders[1].scheduled(startsOn: DateTime(2026, 9, 2), previous: orders[4], finishFirst: 2),
      ]) {
        final s = AppSettings.fromJson(AppSettings(newOrder: o).toJson());
        expect(s.newOrder, o);
      }
    });

    test('old data, and what cannot be read, is mushaf order', () {
      expect(const AppSettings().toJson().containsKey('newOrder'), isFalse);
      for (final bad in [
        null,
        'x',
        3,
        {'kind': 'unknown'},
        {'kind': 'surahs'},
        {'kind': 'surahs', 'surahs': [0, 'a', 200]},
        {'kind': 'fromPlace', 'surah': 'x'},
      ]) {
        final s = AppSettings.fromJson({'dailyVerseTarget': 7, 'newOrder': bad});
        expect(s.newOrder, MemorizationOrder.mushaf);
        expect(s.dailyVerseTarget, 7);
      }
      expect(MemorizationOrder.fromJson(const {'kind': 'surahs', 'surahs': [67, 67, 300, 36]}).surahs, [67, 36]);
      expect(MemorizationOrder.fromJson(const {'kind': 'fromPlace', 'surah': 2, 'ayah': 900}).startAyah, 286);
    });
  });

  group('in the app', () {
    late DateTime now;
    late AppStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      now = DateTime(2026, 9, 13, 9);
      store = AppStore(clock: () => now);
      await store.load();
    });

    Future<void> recordNew() async {
      final t = store.todayPlan.newTasks.firstWhere((t) => !t.done);
      now = now.add(const Duration(minutes: 5));
      await store.recordSession(
          surahId: t.surahId, startVerse: t.startVerse, endVerse: t.endVerse, type: SessionType.newMemorization, quality: .8);
    }

    Future<void> tomorrow() async {
      now = DateTime(now.year, now.month, now.day + 1, 9);
      await store.refreshIfDayChanged();
    }

    List<String> newIds() => store.todayPlan.newTasks.map((t) => t.id).toList();

    test('before anything is recorded a change holds today', () async {
      await store.setNewOrder(orders[1]);
      expect(newIds().first, '114:1-6');
    });

    test('once the new part of today is recorded, the change begins tomorrow', () async {
      await recordNew();
      await store.setNewOrder(orders[1]);
      expect(newIds(), ['1:1-7'], reason: 'today stays as it is');
      expect(store.todayPlan.newTasks.every((t) => t.done), isTrue);
      expect(store.weekPlan[1].newTasks.first.id, '114:1-6');
      expect(store.planIfUntouched(DateTime(2026, 9, 14)).newTasks.first.id, '114:1-6');
      await tomorrow();
      expect(newIds().first, '114:1-6');
    });

    test('a second change on the same day still leaves today alone, and going back undoes it', () async {
      await recordNew();
      await store.setNewOrder(orders[1]);
      await store.setNewOrder(orders[4]);
      expect(newIds(), ['1:1-7']);
      expect(store.weekPlan[1].newTasks.first.surahId, 67);
      await store.setNewOrder(MemorizationOrder.mushaf);
      expect(store.settings.newOrder, MemorizationOrder.mushaf);
    });

    test('in the middle of a surah: leave it now, or finish it first', () async {
      await recordNew();
      await tomorrow();
      await recordNew(); // 2:1-9
      await tomorrow();
      expect(store.surahInProgress, 2);
      expect(store.surahLeftBy(orders[1]), 2);
      expect(store.surahLeftBy(orders[0]), isNull, reason: 'it goes on with Al-Baqarah anyway');

      await store.setNewOrder(orders[1], finishFirst: 2);
      expect(newIds(), ['2:10-17']);
      await store.setNewOrder(orders[1]);
      expect(newIds().first, '114:1-6');
      expect(store.allSets.firstWhere((s) => s.id == '2:1-9').isStarted, isTrue, reason: 'nothing is lost');
      expect(store.todayPlan.recentTasks, isNotEmpty);
    });

    test('a surah is finished first, then the order runs', () async {
      final sets = QuranData.allSets();
      final almost = [
        for (final s in sets)
          s.surahId == 1 || s.surahId == 2 && s.endVerse < 280
              ? MemorizationRules.applySession(s,
                  at: DateTime(2026, 8, 1), quality: .8, asOldReview: false, oldReviewCycleDays: 5)
              : s,
      ];
      const settings = AppSettings(dailyVerseTarget: 30, newOrder: MemorizationOrder(kind: OrderKind.ammaFirst, finishFirst: 2));
      final taken = portions(settings, from: almost, days: 1).single;
      expect(taken.first.surahId, 2);
      expect(taken.firstWhere((s) => s.surahId != 2).surahId, 114);
    });

    test('the order survives a restart and a backup, and a backup without one plans by the mushaf', () async {
      await store.setNewOrder(orders[1]);
      final again = AppStore(clock: () => now);
      await again.load();
      expect(again.settings.newOrder, orders[1]);

      final json = store.exportJson();
      await store.resetAll();
      expect(store.settings.newOrder, MemorizationOrder.mushaf);
      await store.importJson(json);
      expect(newIds().first, '114:1-6');

      (json['settings'] as Map).remove('newOrder');
      await store.importJson(json);
      expect(newIds(), ['1:1-7']);
    });
  });
}
