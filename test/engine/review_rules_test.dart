import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/services/memorization_rules.dart';
import 'package:kottab/services/prior_knowledge_service.dart';
import 'package:kottab/services/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The rules decided in docs/08 § 8.8: repeats of a day, the real daily
/// amount, the length of the first pass, and the daily cap after a break.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  VerseSet session(VerseSet s, int day, {int hour = 10, double q = 0.8, bool old = false}) =>
      MemorizationRules.applySession(
        s,
        at: DateTime(2026, 9, day, hour),
        quality: q,
        asOldReview: old,
        oldReviewCycleDays: 5,
      );
  VerseSet fresh() => VerseSet.fresh(surahId: 2, startVerse: 1, endVerse: 9);

  group('repeats on the same day', () {
    test('count a quarter of a review each', () {
      var s = session(fresh(), 1);
      s = session(s, 1, hour: 12);
      expect(s.graduationPoints, 0.25, reason: 'the day it was started counts as a day too');
      s = session(s, 2);
      expect(s.graduationPoints, 1.25);
      s = session(s, 2, hour: 20);
      expect(s.successStreak, 1);
      expect(s.graduationPoints, 1.5);
      expect(s.progress(3), 0.5);
    });

    test('three reviews in one day are not enough; many small ones add up', () {
      var s = session(fresh(), 1);
      for (var i = 0; i < 11; i++) {
        s = session(s, 1, hour: 11 + i);
      }
      expect(s.isMemorized, isFalse, reason: '11 quarters');
      expect(session(s, 1, hour: 23).isMemorized, isTrue, reason: '12 quarters');
    });

    test('a failure clears them, a middling repeat leaves them', () {
      var s = session(session(fresh(), 1), 1, hour: 12);
      expect(session(s, 1, hour: 13, q: 0.6).graduationPoints, 0.25);
      s = session(s, 1, hour: 13, q: 0.3);
      expect(s.graduationPoints, 0);
      expect(s.repeatCount, 0);
    });

    test('spaced repetition takes one step a day; a failed repeat still resets it', () {
      final first = session(session(fresh(), 1), 10, old: true);
      final again = session(first, 10, hour: 20, old: true);
      expect(again.intervalDays, first.intervalDays);
      expect(again.repetitionCount, first.repetitionCount);
      expect(again.nextReviewAt, first.nextReviewAt);
      final failed = session(first, 10, hour: 20, q: 0.2, old: true);
      expect(failed.intervalDays, 1);
      expect(failed.repetitionCount, 0);
    });

    test('survive storage', () {
      final s = session(session(fresh(), 1), 1, hour: 12);
      expect(VerseSet.fromJson(s.toJson()).graduationPoints, 0.25);
    });
  });

  group('the real daily amount', () {
    test('sets are not split: small targets give more, 10 gives about 8', () {
      final sets = QuranData.allSets();
      for (final target in [1, 2, 3, 5]) {
        expect(Scheduler.realDailyVerses(sets, target), inInclusiveRange(7, 9), reason: 'target $target');
      }
      expect(Scheduler.realDailyVerses(sets, 10), 8);
      expect(Scheduler.realDailyVerses(sets, 30), inInclusiveRange(28, 32));
    });

    test('nothing left to memorize: 0', () {
      final done = [for (final s in QuranData.allSets()) session(s, 1)];
      expect(Scheduler.realDailyVerses(done, 10), 0);
    });
  });

  group('first pass over prior knowledge', () {
    final now = DateTime(2026, 9, 13, 10);
    const settings = AppSettings();
    final all = {for (final s in QuranData.getAllSurahs()) s.id: s.verseCount};

    PriorKnowledgeResult apply(int? days, {List<VerseSet>? sets, bool respread = false}) =>
        PriorKnowledgeService.apply(
          allSets: sets ?? QuranData.allSets(),
          knownUpTo: all,
          settings: settings,
          now: now,
          firstPassDays: days,
          respread: respread,
        );

    test('thirty juz: ten months at the usual pace, or the length the user picks', () {
      expect(apply(null).firstPassDays, greaterThan(280));
      for (final days in [30, 60, 90, 180]) {
        final r = apply(days);
        expect(r.firstPassDays, days);
        final perDay = <DateTime, int>{};
        for (final s in r.sets.where((s) => s.nextReviewAt != null)) {
          perDay[s.nextReviewAt!] = (perDay[s.nextReviewAt!] ?? 0) + s.verseCount;
        }
        expect(perDay.length, days, reason: 'no empty day');
        for (final verses in perDay.values) {
          expect(verses, closeTo(r.firstPassDailyVerses, 12));
        }
      }
    });

    test('the daily cap leaves the chosen pace alone', () {
      final r = apply(30);
      var sets = r.sets;
      for (var d = 0; d <= 30; d++) {
        final day = MemorizationRules.addDays(now, d);
        final plan = Scheduler.buildPlan(
          day: day,
          allSets: sets,
          settings: settings,
          firstPassDailyVerses: r.firstPassDailyVerses,
        );
        expect(plan.deferredVerses, 0, reason: 'day $d');
        final done = {for (final t in plan.allTasks) for (final s in t.sets) s.id: t.lane};
        sets = [
          for (final s in sets)
            if (done[s.id] case final lane?)
              MemorizationRules.applySession(s,
                  at: day, quality: 0.8, asOldReview: lane == SessionType.oldReview, oldReviewCycleDays: 5)
            else
              s,
        ];
      }
      expect(sets.where((s) => s.sessionCount == 0), isEmpty, reason: 'everything was reviewed once');
    });

    test('changing the length schedules again only what was never reviewed', () {
      final first = apply(180).sets;
      final reviewed = first.firstWhere((s) => s.nextReviewAt != null);
      final sets = [
        for (final s in first)
          if (s.id == reviewed.id)
            MemorizationRules.applySession(s, at: now, quality: 0.8, asOldReview: true, oldReviewCycleDays: 5)
          else
            s,
      ];
      final r = apply(30, sets: sets, respread: true);
      expect(r.firstPassDays, 30);
      final kept = r.sets.firstWhere((s) => s.id == reviewed.id);
      expect(kept.nextReviewAt, sets.firstWhere((s) => s.id == reviewed.id).nextReviewAt);
    });

    test('the choice is stored and an unchanged answer moves nothing', () async {
      SharedPreferences.setMockInitialValues({});
      var store = AppStore(clock: () => now);
      await store.load();
      await store.applyPriorKnowledge(all, firstPassDays: 60);
      store = AppStore(clock: () => MemorizationRules.addDays(now, 3));
      await store.load();
      expect(store.priorKnowledge.firstPassDays, 60);
      expect(store.priorKnowledge.firstPassDailyVerses, greaterThan(100));
      final due = store.setById('112:1-4').nextReviewAt;
      final daily = store.priorKnowledge.firstPassDailyVerses;
      await store.applyPriorKnowledge(all, firstPassDays: 60);
      expect(store.setById('112:1-4').nextReviewAt, due);
      expect(store.priorKnowledge.firstPassDailyVerses, daily);
      expect(store.priorKnowledge.firstPassDays, 60);
    });
  });

  group('the daily cap on old reviews', () {
    /// Follows the plan for [days] days, skipping 100–113 when [pause].
    Map<int, ({int old, int deferred})> follow(AppSettings settings, {required bool pause, int days = 140}) {
      var sets = QuranData.allSets();
      final log = <int, ({int old, int deferred})>{};
      for (var d = 0; d < days; d++) {
        if (pause && d >= 100 && d < 114) continue;
        final day = MemorizationRules.addDays(DateTime(2026, 1, 1), d);
        final plan = Scheduler.buildPlan(day: day, allSets: sets, settings: settings);
        final old = plan.laneVerses(SessionType.oldReview);
        log[d] = (old: old, deferred: plan.deferredVerses);
        final byId = {for (final s in sets) s.id: s};
        for (final task in plan.allTasks) {
          for (final s in task.sets) {
            byId[s.id] = MemorizationRules.applySession(
              s,
              at: day.add(const Duration(hours: 12)),
              quality: 0.8,
              asOldReview: task.lane == SessionType.oldReview,
              oldReviewCycleDays: settings.oldReviewCycleDays,
            );
          }
          sets = [for (final s in sets) byId[s.id]!];
          // Recording never brings a task in or takes one away.
          final after = Scheduler.buildPlan(day: day, allSets: sets, settings: settings);
          expect(after.laneVerses(SessionType.oldReview), old, reason: 'day $d');
          expect(after.deferredVerses, plan.deferredVerses, reason: 'day $d');
        }
      }
      return log;
    }

    for (final (name, settings) in [
      ('defaults', const AppSettings()),
      ('30 ayat, small window', const AppSettings(dailyVerseTarget: 30, reviewWindowVerses: 5)),
      ('one rubʿ a day', const AppSettings(paceUnit: PaceUnit.rub)),
    ]) {
      test('$name: never reached without a break; after 14 days off the backlog is gone in ten', () {
        expect(follow(settings, pause: false).values.where((d) => d.deferred > 0), isEmpty);
        final log = follow(settings, pause: true);
        final before = [for (var d = 80; d < 100; d++) log[d]!.old].reduce((a, b) => a > b ? a : b);
        expect(log[114]!.deferred, greaterThan(0), reason: 'the first day back is not everything at once');
        expect(log[114]!.old, lessThan(before * 3.5));
        expect(log.entries.where((e) => e.key >= 124 && e.value.deferred > 0), isEmpty);
      });
    }
  });
}
