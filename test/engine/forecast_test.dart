import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/memorization_order.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/services/forecast_service.dart';
import 'package:kottab/services/memorization_rules.dart';
import 'package:kottab/services/milestones.dart';
import 'package:kottab/services/scheduler.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// docs/08 § 8.12: when it would be finished, what was reached, coming back.
void main() {
  final today = DateTime(2026, 9, 13);

  VerseSet begin(VerseSet s, DateTime at) =>
      MemorizationRules.applySession(s, at: at, quality: .8, asOldReview: false, oldReviewCycleDays: 5);

  /// The day each set is started when the scheduler's own plans are followed.
  Map<String, int> byScheduler(AppSettings settings, List<VerseSet> from, {List<String> queue = const []}) {
    var sets = from;
    var left = [...queue];
    final dayOf = <String, int>{};
    for (var i = 0; sets.any((s) => !s.isStarted); i++) {
      final day = MemorizationRules.addDays(today, i);
      final plan = Scheduler.buildPlan(day: day, allSets: sets, settings: settings, repeatQueue: left);
      final ids = {for (final t in plan.newTasks) if (!t.done) for (final s in t.sets) s.id};
      for (final id in ids) {
        dayOf[id] = i;
      }
      final chunk = {
        for (final s in Scheduler.repeatChunk(left, {for (final s in sets) s.id: s}, settings, day)) s.id
      };
      left = [for (final id in left) if (!chunk.contains(id)) id];
      if (ids.isEmpty) continue;
      sets = [for (final s in sets) ids.contains(s.id) ? begin(s, day.add(const Duration(hours: 9))) : s];
    }
    return dayOf;
  }

  group('by the plan', () {
    final somethingKnown = [
      for (final s in QuranData.allSets())
        s.surahId >= 105 || s.surahId == 2 && s.endVerse <= 100 || s.id == '3:10-14'
            ? begin(s, DateTime(2026, 8, 1))
            : s,
    ];
    final cases = {
      '30 ayat': const AppSettings(dailyVerseTarget: 30),
      '20 ayat, five days': const AppSettings(dailyVerseTarget: 20, memorizationDays: {1, 2, 3, 4, 6}),
      'half a ḥizb': const AppSettings(paceUnit: PaceUnit.rub, rubPerDay: 2),
      'half a ḥizb, the thirtieth juz first': const AppSettings(
          paceUnit: PaceUnit.rub, rubPerDay: 2, newOrder: MemorizationOrder(kind: OrderKind.ammaFirst)),
      '30 ayat, an order that begins tomorrow': AppSettings(
        dailyVerseTarget: 30,
        newOrder: const MemorizationOrder(kind: OrderKind.surahs, surahs: [36, 67])
            .scheduled(startsOn: DateTime(2026, 9, 14), previous: MemorizationOrder.mushaf),
      ),
    };
    for (final MapEntry(key: name, value: settings) in cases.entries) {
      test('is what the scheduler does, day by day: $name', () {
        final expected = byScheduler(settings, somethingKnown);
        final forecast = ForecastService.byPlan(today: today, allSets: somethingKnown, settings: settings)!;
        for (var surah = 1; surah <= 114; surah++) {
          final days = [for (final s in QuranData.setsForSurah(surah)) if (expected[s.id] != null) expected[s.id]!];
          expect(forecast.daysFor(ForecastGoal.surah(surah)),
              days.isEmpty ? null : days.reduce((a, b) => a > b ? a : b) + 1,
              reason: 'surah $surah');
        }
      });
    }

    test('new material waits for a repeat that is running', () {
      const settings = AppSettings(dailyVerseTarget: 30);
      final queue = [for (final s in somethingKnown) if (s.surahId == 2 && s.isStarted) s.id];
      final expected = byScheduler(settings, somethingKnown, queue: queue);
      final forecast =
          ForecastService.byPlan(today: today, allSets: somethingKnown, settings: settings, repeatQueue: queue)!;
      expect(forecast.daysFor(ForecastGoal.surah(1)), expected['1:1-7']! + 1);
      expect(forecast.daysFor(ForecastGoal.surah(1)), greaterThan(4));
      expect(forecast.daysFor(ForecastGoal.quran), expected.values.reduce((a, b) => a > b ? a : b) + 1);
    });

    test('review only has no forecast, and a finished Quran nothing left', () {
      final all = QuranData.allSets();
      expect(ForecastService.byPlan(today: today, allSets: all, settings: const AppSettings(memorizationDays: {})), isNull);
      final done = [for (final s in all) begin(s, DateTime(2026, 8, 1))];
      final forecast = ForecastService.byPlan(today: today, allSets: done, settings: const AppSettings())!;
      expect(forecast.daysFor(ForecastGoal.quran), isNull);
      expect(ForecastGoal.current(MemorizationOrder.mushaf, done), isNull);
    });

    test('is quick at the slowest pace', () {
      final watch = Stopwatch()..start();
      ForecastService.byPlan(
          today: today, allSets: QuranData.allSets(), settings: const AppSettings(dailyVerseTarget: 1, memorizationDays: {5}));
      expect(watch.elapsedMilliseconds, lessThan(1000));
    });
  });

  test('the goal at hand follows the order', () {
    final all = QuranData.allSets();
    String goal(MemorizationOrder o, [List<VerseSet>? sets]) => ForecastGoal.current(o, sets ?? all)!.label;
    expect(goal(MemorizationOrder.mushaf), 'سورة الفاتحة');
    expect(goal(const MemorizationOrder(kind: OrderKind.ammaFirst)), 'جزء عمّ');
    expect(goal(const MemorizationOrder(kind: OrderKind.ammaFirst, finishFirst: 2)), 'سورة البقرة');
    expect(goal(const MemorizationOrder(kind: OrderKind.surahs, surahs: [36])), 'سورة يس');
    expect(goal(const MemorizationOrder(kind: OrderKind.surahs, surahs: [36, 67])), 'السور التي اخترتها');
    const both = MemorizationOrder(kind: OrderKind.baqarahThenAmma);
    expect(goal(both), 'سورة البقرة');
    final baqarah = [for (final s in all) s.surahId == 2 ? begin(s, today) : s];
    expect(goal(both, baqarah), 'جزء عمّ');
    final amma = [for (final s in baqarah) s.surahId >= 78 ? begin(s, today) : s];
    expect(goal(both, amma), 'سورة الفاتحة');
  });

  test('estimates get coarser the further away they are', () {
    expect({
      for (final d in [1, 2, 3, 11, 14, 15, 21, 60, 61, 100, 330, 340, 365, 550, 730, 887, 1100, 2000])
        d: ArabicNumbers.formatEstimate(d),
    }, {
      1: 'يوم واحد',
      2: 'نحو يومين',
      3: 'نحو ٣ أيام',
      11: 'نحو ١١ يومًا',
      14: 'نحو ١٤ يومًا',
      15: 'نحو أسبوعين',
      21: 'نحو ٣ أسابيع',
      60: 'نحو ٩ أسابيع',
      61: 'نحو شهرين',
      100: 'نحو ٣ أشهر',
      330: 'نحو ١١ شهرًا',
      340: 'نحو ١١ شهرًا',
      365: 'نحو سنة',
      550: 'نحو سنة ونصف',
      730: 'نحو سنتين',
      887: 'نحو سنتين ونصف',
      1100: 'نحو ٣ سنوات',
      2000: 'نحو ٥ سنوات ونصف',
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

    Future<RecordResult> record(String id) {
      now = now.add(const Duration(minutes: 1));
      final s = QuranData.findSet(id)!;
      return store.recordSession(
          surahId: s.surahId, startVerse: s.startVerse, endVerse: s.endVerse, type: SessionType.newMemorization, quality: .8);
    }

    Future<void> nextDay([int days = 1]) async {
      now = DateTime(now.year, now.month, now.day + days, 9);
      await store.refreshIfDayChanged();
    }

    test('the own pace waits for two weeks and four days of new material, and counts the days off', () async {
      for (var i = 0; i < 4; i++) {
        expect(store.pastPace, isNull);
        await record(store.nextNewSet()!.id);
        await nextDay();
      }
      expect(store.pastPace, isNull, reason: 'five days of use');
      await nextDay(9); // the 14th day
      final verses = [for (final s in store.allSets) if (s.isStarted) s.verseCount].reduce((a, b) => a + b);
      expect(store.pastPace!.versesPerDay, closeTo(verses / 14, 0.001));
      // Reviews do not count.
      await record('1:1-7');
      expect(store.pastPace!.versesPerDay, closeTo(verses / 14, 0.001));
      final order = store.settings.newOrder;
      final left = [for (final s in store.allSets) if (s.surahId == 2 && !s.isStarted) s.verseCount].reduce((a, b) => a + b);
      expect(store.pastPace!.daysFor(ForecastGoal.surah(2), order, store.allSets), (left / (verses / 14)).ceil());
      await nextDay(40);
      expect(store.pastPace, isNull, reason: 'nothing new in four weeks: no pace');
    });

    test('what was known before is not the user\'s pace', () async {
      await store.applyPriorKnowledge({2: 286, 3: 200});
      for (var i = 0; i < 4; i++) {
        await record(store.nextNewSet()!.id);
        await nextDay();
      }
      await nextDay(12);
      expect(store.pastPace!.versesPerDay, lessThan(5));
    });

    test('the greatest thing completed is named', () async {
      expect((await record('1:1-7')).milestone!.text, 'أتممت سورة الفاتحة');
      expect((await record('2:1-9')).milestone, isNull);
      expect((await record('1:1-7')).milestone, isNull, reason: 'a review completes nothing');
      expect((await record('2:10-17')).milestone, isNull);
      expect((await record('2:18-25')).milestone!.kind, MilestoneKind.rub);
      expect(store.milestonesToday.first.text, 'أتممت سورة الفاتحة');
      await nextDay();
      expect(store.milestonesToday, isEmpty);
    });

    test('half of a long surah, a ḥizb, a juz, the Quran', () {
      final all = QuranData.allSets();
      List<MilestoneKind> kinds(bool Function(VerseSet) before, bool Function(VerseSet) fresh) => [
            for (final m in Milestone.reached(
              [for (final s in all) before(s) || fresh(s) ? begin(s, today) : s],
              {for (final s in all) if (fresh(s)) s.id},
            )) m.kind,
          ];
      bool upTo(VerseSet s, int ayah) => s.surahId == 1 || s.surahId == 2 && s.endVerse <= ayah;
      final half = all.firstWhere((s) => s.surahId == 2 && s.endVerse >= 143);
      expect(kinds((s) => upTo(s, half.startVerse), (s) => s.id == half.id), contains(MilestoneKind.halfSurah));
      final lastOfJuz = all.lastWhere((s) => s.surahId == 2 && s.endVerse <= 141);
      expect(kinds((s) => upTo(s, lastOfJuz.startVerse), (s) => s.id == lastOfJuz.id).first, MilestoneKind.juz);
      expect(kinds((s) => s.surahId != 114, (s) => s.surahId == 114).first, MilestoneKind.quran);
      expect(const Milestone(MilestoneKind.juz, 30).text, 'أتممت جزء عمّ');
    });

    test('welcomed back after three days, until something is recorded', () async {
      expect(store.isBackAfterBreak, isFalse, reason: 'a new user was never here');
      await record('1:1-7');
      await nextDay(2);
      expect(store.isBackAfterBreak, isFalse);
      await nextDay();
      expect(store.isBackAfterBreak, isTrue);
      await record('2:1-9');
      expect(store.isBackAfterBreak, isFalse);
    });
  });
}
