import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/app_repository.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/daily_plan.dart';
import 'package:kottab/models/prior_knowledge.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/services/prior_knowledge_service.dart';
import 'package:kottab/services/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const settings = AppSettings(dailyVerseTarget: 10, reviewWindowVerses: 20, oldReviewCycleDays: 5);
  final wizardDay = DateTime(2026, 9, 13, 10);
  List<String> ids(Iterable<PlannedTask> tasks) => tasks.map((t) => t.id).toList();

  group('service', () {
    test('answers cover whole sets only: the entered ayah is snapped down', () {
      // Al-Baqarah's sets around 200: 189–195, 196–202, 203–210.
      expect(PriorKnowledgeService.snapDown(2, 205), 202);
      expect(PriorKnowledgeService.snapDown(2, 202), 202);
      expect(PriorKnowledgeService.snapDown(2, 200), 195);
      expect(PriorKnowledgeService.snapDown(2, 8), 0, reason: 'not even the first set');
      expect(PriorKnowledgeService.snapDown(1, 7), 7);
      expect(PriorKnowledgeService.knownSetIds({2: 25}), {'2:1-9', '2:10-17', '2:18-25'});
      expect(PriorKnowledgeService.knownVerseCount({1: 7, 2: 202, 3: 51}), 7 + 202 + 51);
    });

    test('the example: Al-Baqarah 202 + Āl ʿImrān 51 (+ Al-Fatiha)', () {
      final r = PriorKnowledgeService.apply(
        allSets: QuranData.allSets(),
        knownUpTo: {1: 7, 2: 202, 3: 51},
        settings: settings,
        now: wizardDay,
      );
      expect(r.startingSet!.id, '2:203-210');
      expect(r.windowSeedIds, ['2:196-202', '2:189-195', '2:183-188'],
          reason: '7 + 7 + 6 = 20 ayat before the start, newest first');

      final byId = {for (final s in r.sets) s.id: s};
      final seed = byId['2:196-202']!;
      expect(seed.isMemorized, isTrue);
      expect(seed.priorKnowledge, isTrue);
      expect(seed.startedAt, DateTime(2026, 9, 12, 12), reason: 'started "yesterday"');
      expect(byId['2:189-195']!.startedAt!.isBefore(seed.startedAt!), isTrue);
      expect(seed.nextReviewAt, isNull);

      // Everything else known is memorized, prior, and spread over the old lane.
      final fatiha = byId['1:1-7']!;
      expect(fatiha.isMemorized, isTrue);
      expect(fatiha.priorKnowledge, isTrue);
      expect(fatiha.startedAt, isNull);
      expect(fatiha.nextReviewAt, DateTime(2026, 9, 14));
      expect(fatiha.repetitionCount, 1);
      expect(fatiha.intervalDays, 30);
      expect(byId['2:10-17']!.nextReviewAt, DateTime(2026, 9, 14), reason: '7 + 9 = 16 < 20: the third set still opens on day 2');
      expect(byId['2:18-25']!.nextReviewAt, DateTime(2026, 9, 15), reason: '24 ayat before it: day 3');
      expect(byId['3:43-51']!.isMemorized, isTrue);
      expect(byId['3:52-59']!.isStarted, isFalse);
      expect(byId['2:203-210']!.isStarted, isFalse);
      expect(r.sets.where((s) => s.priorKnowledge).length, 1 + 25 + 6);
    });

    test('day one plan: new from the starting point, the seeds as one recent task, nothing old', () {
      final r = PriorKnowledgeService.apply(
        allSets: QuranData.allSets(),
        knownUpTo: {1: 7, 2: 202, 3: 51},
        settings: settings,
        now: wizardDay,
      );
      final plan = Scheduler.buildPlan(day: wizardDay, allSets: r.sets, settings: settings);
      expect(ids(plan.newTasks), ['2:203-210']);
      expect(ids(plan.recentTasks), ['2:183-202']);
      expect(plan.recentTasks.single.sets.length, 3);
      expect(plan.oldTasks, isEmpty);

      // Day two: the first 20-ayat slice of the prior material is due, as
      // one task per surah.
      final day2 = Scheduler.buildPlan(day: DateTime(2026, 9, 14), allSets: r.sets, settings: settings);
      expect(ids(day2.oldTasks), ['1:1-7', '2:1-17']);
      expect(ids(day2.recentTasks), ['2:183-202'], reason: 'nothing new was started on day one');
      expect(ids(day2.newTasks), ['2:203-210']);
    });

    test('with the ḥizb pace the seed and the spread are counted in quarters', () {
      final rub = settings.copyWith(paceUnit: PaceUnit.rub, rubPerDay: 1, reviewWindowRubs: 1);
      final r = PriorKnowledgeService.apply(
        allSets: QuranData.allSets(),
        knownUpTo: {1: 7, 2: 202},
        settings: rub,
        now: wizardDay,
      );
      // Rubʿ 12 is 2:189–202: the whole quarter before the start is the seed.
      expect(r.windowSeedIds, ['2:196-202', '2:189-195']);
      final byId = {for (final s in r.sets) s.id: s};
      // Rubʿ 1 (Al-Fatiha + 2:1–25) on day 2, rubʿ 2 on day 3, …
      for (final id in ['1:1-7', '2:1-9', '2:18-25']) {
        expect(byId[id]!.nextReviewAt, DateTime(2026, 9, 14), reason: id);
      }
      expect(byId['2:26-34']!.nextReviewAt, DateTime(2026, 9, 15));
      expect(byId['2:44-51']!.nextReviewAt, DateTime(2026, 9, 16));

      final day1 = Scheduler.buildPlan(day: wizardDay, allSets: r.sets, settings: rub);
      expect(ids(day1.recentTasks), ['2:189-202']);
      expect(ids(day1.newTasks), ['2:203-218'], reason: 'rubʿ 13 to its marker');
      final day2 = Scheduler.buildPlan(day: DateTime(2026, 9, 14), allSets: r.sets, settings: rub);
      expect(ids(day2.oldTasks), ['1:1-7', '2:1-25'], reason: 'one quarter, cut at the surah');
    });

    test('re-running keeps scheduled prior sets, un-marking resets them', () {
      final first = PriorKnowledgeService.apply(
        allSets: QuranData.allSets(),
        knownUpTo: {1: 7, 2: 202, 3: 51},
        settings: settings,
        now: wizardDay,
      );
      final again = PriorKnowledgeService.apply(
        allSets: first.sets,
        knownUpTo: {1: 7, 2: 202},
        settings: settings,
        now: wizardDay.add(const Duration(hours: 2)),
      );
      final byId = {for (final s in again.sets) s.id: s};
      expect(byId['3:1-7']!.isStarted, isFalse, reason: 'Āl ʿImrān is no longer claimed');
      expect(byId['3:1-7']!.priorKnowledge, isFalse);
      expect(byId['2:1-9']!.nextReviewAt, DateTime(2026, 9, 14), reason: 'schedule kept');
      expect(again.startingSet!.id, '2:203-210');

      // Days later, prior reviews that fell due meanwhile are spread again
      // from tomorrow instead of piling up.
      final later = PriorKnowledgeService.apply(
        allSets: again.sets,
        knownUpTo: {1: 7, 2: 202},
        settings: settings,
        now: wizardDay.add(const Duration(days: 3)),
      );
      expect({for (final s in later.sets) s.id: s}['2:1-9']!.nextReviewAt, DateTime(2026, 9, 17));
    });

    test('reach decisions: the starting surah is never asked; changed ranges are asked again', () {
      final d = PriorKnowledgeService.reconcileDecisions(
        previous: {3: ReachDecision.continueNew, 4: ReachDecision.repeatFirst},
        previousKnownUpTo: {2: 202, 3: 51, 4: 30},
        knownUpTo: {2: 202, 3: 59, 4: 30},
        startingSurahId: 2,
      );
      expect(d[2], ReachDecision.windowSeed);
      expect(d.containsKey(3), isFalse, reason: 'Āl ʿImrān changed from 51 to 59');
      expect(d[4], ReachDecision.repeatFirst);
    });
  });

  group('store', () {
    late DateTime now;
    AppStore newStore() => AppStore(repository: AppRepository(), clock: () => now);

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      now = wizardDay;
    });

    Future<AppStore> loaded() async {
      final s = newStore();
      await s.load();
      return s;
    }

    Future<void> day(AppStore store, int d) async {
      now = DateTime(2026, 9, d, 9);
      await store.refreshIfDayChanged();
    }

    test('answers are applied, counted, persisted and exported', () async {
      var store = await loaded();
      await store.applyPriorKnowledge({1: 7, 2: 205, 3: 51});
      expect(store.priorKnowledge.knownUpTo, {1: 7, 2: 202, 3: 51}, reason: '205 snaps to 202');
      expect(store.statistics.memorizedVerses, 260);
      expect(store.statistics.memorizedSurahs, 1);
      expect(store.surahById(2).memorizedPercentage, closeTo(202 / 286, 0.001));
      expect(store.todayPlan.newTasks.single.id, '2:203-210');
      expect(store.pendingReachPrompt, isNull, reason: 'the starting surah is the window seed');
      expect(store.priorKnowledge.reachDecisions[2], ReachDecision.windowSeed);

      store = await loaded();
      expect(store.priorKnowledge.knownUpTo, {1: 7, 2: 202, 3: 51});
      expect(store.setById('2:196-202').priorKnowledge, isTrue);
      expect(store.setById('2:196-202').isMemorized, isTrue);

      final document = jsonDecode(jsonEncode(store.exportJson())) as Map<String, dynamic>;
      SharedPreferences.setMockInitialValues({});
      final other = await loaded();
      await other.importJson(document);
      expect(other.priorKnowledge.knownUpTo, {1: 7, 2: 202, 3: 51});
      expect(other.setById('1:1-7').priorKnowledge, isTrue);
    });

    test('reaching a surah with known ayat asks once; «repeat first» queues it at the window pace', () async {
      final store = await loaded();
      await store.applyPriorKnowledge({1: 7, 2: 280, 3: 51});
      expect(store.priorKnowledge.knownUpTo[2], 277, reason: '280 snaps down to the set 272–277');
      expect(store.todayPlan.newTasks.single.id, '2:278-286', reason: '5 + 4 ayat: closest to 10, one task');
      expect(store.pendingReachPrompt, isNull);
      await store.recordSession(surahId: 2, startVerse: 278, endVerse: 286, type: SessionType.newMemorization, quality: 0.9);

      await day(store, 14);
      expect(store.todayPlan.newTasks.single.id, '3:52-59', reason: 'the known part of Āl ʿImrān is skipped');
      expect(store.pendingReachPrompt, 3);

      await store.answerReachPrompt(3, repeatFirst: true);
      expect(store.pendingReachPrompt, isNull);
      expect(store.priorKnowledge.repeatQueue, ['3:1-7', '3:8-14', '3:15-23', '3:24-32', '3:33-42', '3:43-51']);
      expect(store.todayPlan.newTasks, isEmpty, reason: 'new material pauses');
      expect(ids(store.todayPlan.recentTasks), contains('3:1-23'), reason: '7 + 7 + 9 = 23 ≥ 20: one task');
      expect(ids(store.todayPlan.recentTasks), isNot(contains('3:24-32')), reason: '20 ayat per day');
      expect(store.laneFor(store.setById('3:1-7')), SessionType.recentReview);

      final before = store.setById('3:1-7').nextReviewAt;
      final r = await store.recordSession(surahId: 3, startVerse: 1, endVerse: 23, type: SessionType.recentReview, quality: 0.9);
      expect(r.session.setIds, ['3:1-7', '3:8-14', '3:15-23']);
      expect(store.setById('3:1-7').nextReviewAt!.isAfter(before!), isTrue,
          reason: 'a repeat takes a spaced-repetition step (docs/08 § 8.14)');
      expect(store.todayPlan.recentTasks.firstWhere((t) => t.id == '3:1-23').done, isTrue);
      expect(ids(store.todayPlan.recentTasks), isNot(contains('3:24-32')), reason: 'the day stays as planned');
      expect(store.todayPlan.newTasks, isEmpty);

      await day(store, 15);
      expect(store.priorKnowledge.repeatQueue, ['3:24-32', '3:33-42', '3:43-51']);
      expect(ids(store.todayPlan.recentTasks), contains('3:24-51'), reason: '9 + 10 < 20: the third set is included');
      expect(store.todayPlan.newTasks, isEmpty);
      // The week projection consumes the queue too.
      expect(ids(store.weekPlan[1].newTasks), ['3:52-59']);

      // Skip the repeat on the next days: the queue waits, nothing is lost.
      await day(store, 16);
      expect(store.priorKnowledge.repeatQueue, ['3:24-32', '3:33-42', '3:43-51']);
      for (final id in ['3:24-32', '3:33-42']) {
        final s = store.setById(id);
        await store.recordSession(surahId: 3, startVerse: s.startVerse, endVerse: s.endVerse, type: SessionType.recentReview, quality: 0.9);
      }
      await day(store, 17);
      expect(ids(store.todayPlan.recentTasks), contains('3:43-51'));
      await store.recordSession(surahId: 3, startVerse: 43, endVerse: 51, type: SessionType.recentReview, quality: 0.9);
      await day(store, 18);
      expect(store.priorKnowledge.isRepeating, isFalse);
      expect(store.todayPlan.newTasks.single.id, '3:52-59', reason: 'new material resumes');

      final reloaded = await loaded();
      expect(reloaded.priorKnowledge.reachDecisions[3], ReachDecision.repeatFirst);
    });

    test('«continue» skips the repeat; the known sets stay in the spaced cycle', () async {
      final store = await loaded();
      await store.applyPriorKnowledge({1: 7, 2: 280, 3: 51});
      await store.recordSession(surahId: 2, startVerse: 278, endVerse: 286, type: SessionType.newMemorization, quality: 0.9);
      await day(store, 14);
      expect(store.pendingReachPrompt, 3);
      await store.answerReachPrompt(3, repeatFirst: false);
      expect(store.pendingReachPrompt, isNull);
      expect(store.priorKnowledge.isRepeating, isFalse);
      expect(store.todayPlan.newTasks.single.id, '3:52-59');
      expect(store.setById('3:1-7').nextReviewAt, isNotNull);
      await day(store, 15);
      expect(store.pendingReachPrompt, isNull, reason: 'asked once');
    });

    test('correcting from settings: un-marked sets go back to not started, sessions stay', () async {
      final store = await loaded();
      await store.applyPriorKnowledge({1: 7, 2: 202, 3: 51});
      await store.recordSession(surahId: 2, startVerse: 203, endVerse: 210, type: SessionType.newMemorization, quality: 0.9);
      await store.applyPriorKnowledge({1: 7, 2: 150});
      expect(store.priorKnowledge.knownUpTo[2], 149);
      expect(store.setById('3:1-7').isStarted, isFalse);
      expect(store.setById('2:196-202').isStarted, isFalse);
      expect(store.setById('2:142-149').isMemorized, isTrue);
      expect(store.setById('2:203-210').status, MemorizationStatus.inProgress, reason: 'app work is untouched');
      expect(store.sessions.length, 1);
      expect(store.allSets.firstWhere((s) => !s.isStarted).id, '2:150-157', reason: 'the starting point moved back');
      expect(store.weekPlan[1].newTasks.first.id, '2:150-157');
      expect(store.statistics.memorizedVerses, 156);
    });

    test('achievements: existing ones ignore prior knowledge, the past badges recognise it', () async {
      final store = await loaded();
      Map<String, dynamic> by(String id) {
        final a = store.achievements.firstWhere((a) => a.id == id);
        return {'unlocked': a.isUnlocked, 'progress': a.progress};
      }

      await store.applyPriorKnowledge({1: 7, 2: 286, 3: 200});
      expect(by('prior_start')['unlocked'], isTrue);
      expect(by('fatiha')['unlocked'], isFalse, reason: 'Al-Fatiha was not memorized in the app');
      expect(by('verses_100')['progress'], 0.0);
      expect(by('surahs_5')['progress'], 0.0);
      expect(by('juz_5_any')['progress'], closeTo(3 / 5, 0.001), reason: 'ajzāʾ 1–3 complete (juz 4 starts at 3:93)');

      await store.applyPriorKnowledge({1: 7, 2: 286, 3: 200, 4: 176, 5: 120, 6: 165, 7: 206});
      expect(store.achievements.firstWhere((a) => a.id == 'juz_5_any').isUnlocked, isTrue);
      expect(by('juz_15_any')['progress'], closeTo(8 / 15, 0.001), reason: 'ajzāʾ 1–8 complete (juz 9 starts at 7:88)');
      expect(by('surahs_5')['unlocked'], isFalse);
    });

    test('a lapsed prior set earned back in the app stops being prior knowledge', () async {
      final store = await loaded();
      await store.applyPriorKnowledge({1: 7, 2: 202});
      final fatiha = store.setById('1:1-7');
      expect(fatiha.priorKnowledge, isTrue);
      now = fatiha.nextReviewAt!.add(const Duration(hours: 9));
      await store.refreshIfDayChanged();
      expect(ids(store.todayPlan.oldTasks), contains('1:1-7'));
      await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.oldReview, quality: 0.2);
      expect(store.setById('1:1-7').status, MemorizationStatus.inProgress);
      expect(store.setById('1:1-7').priorKnowledge, isTrue);
      for (var i = 0; i < 3; i++) {
        now = now.add(const Duration(days: 1));
        await store.refreshIfDayChanged();
        await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.oldReview, quality: 0.9);
      }
      expect(store.setById('1:1-7').isMemorized, isTrue);
      expect(store.setById('1:1-7').priorKnowledge, isFalse);
    });
  });
}
