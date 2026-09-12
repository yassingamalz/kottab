import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/app_repository.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/app_settings.dart';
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
  List<String> ids(Iterable<dynamic> tasks) => tasks.map((t) => t.set.id as String).toList();

  group('service', () {
    test('answers cover whole sets only: the entered ayah is snapped down', () {
      expect(PriorKnowledgeService.snapDown(2, 205), 200);
      expect(PriorKnowledgeService.snapDown(2, 200), 200);
      expect(PriorKnowledgeService.snapDown(2, 9), 0, reason: 'not even the first set');
      expect(PriorKnowledgeService.snapDown(1, 7), 7);
      expect(PriorKnowledgeService.knownSetIds({2: 25}), {'2:1-10', '2:11-20'});
      expect(PriorKnowledgeService.knownVerseCount({1: 7, 2: 200, 3: 50}), 257);
    });

    test('the example: Al-Baqarah 200 + Āl ʿImrān 50 (+ Al-Fatiha)', () {
      final r = PriorKnowledgeService.apply(
        allSets: QuranData.allSets(),
        knownUpTo: {1: 7, 2: 200, 3: 50},
        settings: settings,
        now: wizardDay,
      );
      expect(r.startingSet!.id, '2:201-210');
      expect(r.windowSeedIds, ['2:191-200', '2:181-190'], reason: '20 ayat before the start, newest first');

      final byId = {for (final s in r.sets) s.id: s};
      final seed = byId['2:191-200']!;
      expect(seed.isMemorized, isTrue);
      expect(seed.priorKnowledge, isTrue);
      expect(seed.startedAt, DateTime(2026, 9, 12, 12), reason: 'started "yesterday"');
      expect(byId['2:181-190']!.startedAt!.isBefore(seed.startedAt!), isTrue);
      expect(seed.nextReviewAt, isNull);

      // Everything else known is memorized, prior, and spread over the old lane.
      final fatiha = byId['1:1-7']!;
      expect(fatiha.isMemorized, isTrue);
      expect(fatiha.priorKnowledge, isTrue);
      expect(fatiha.startedAt, isNull);
      expect(fatiha.nextReviewAt, DateTime(2026, 9, 14));
      expect(fatiha.repetitionCount, 1);
      expect(fatiha.intervalDays, 30);
      expect(byId['2:11-20']!.nextReviewAt, DateTime(2026, 9, 14), reason: '7 + 10 + 10 = 27 → 20/day: the third set is on day 2');
      expect(byId['2:21-30']!.nextReviewAt, DateTime(2026, 9, 15));
      expect(byId['3:41-50']!.isMemorized, isTrue);
      expect(byId['3:51-60']!.isStarted, isFalse);
      expect(byId['2:201-210']!.isStarted, isFalse);
      expect(r.sets.where((s) => s.priorKnowledge).length, 1 + 20 + 5);
    });

    test('day one plan: new from the starting point, the seeds as recent reviews, nothing old', () {
      final r = PriorKnowledgeService.apply(
        allSets: QuranData.allSets(),
        knownUpTo: {1: 7, 2: 200, 3: 50},
        settings: settings,
        now: wizardDay,
      );
      final plan = Scheduler.buildPlan(day: wizardDay, allSets: r.sets, settings: settings);
      expect(ids(plan.newTasks), ['2:201-210']);
      expect(ids(plan.recentTasks), ['2:181-190', '2:191-200']);
      expect(plan.oldTasks, isEmpty);

      // Day two: the first 20-ayat slice of the prior material is due.
      final day2 = Scheduler.buildPlan(day: DateTime(2026, 9, 14), allSets: r.sets, settings: settings);
      expect(ids(day2.oldTasks), ['1:1-7', '2:1-10', '2:11-20']);
      expect(ids(day2.recentTasks), ['2:181-190', '2:191-200'], reason: 'nothing new was started on day one');
      expect(ids(day2.newTasks), ['2:201-210']);
    });

    test('re-running keeps scheduled prior sets, un-marking resets them', () {
      final first = PriorKnowledgeService.apply(
        allSets: QuranData.allSets(),
        knownUpTo: {1: 7, 2: 200, 3: 50},
        settings: settings,
        now: wizardDay,
      );
      final again = PriorKnowledgeService.apply(
        allSets: first.sets,
        knownUpTo: {1: 7, 2: 200},
        settings: settings,
        now: wizardDay.add(const Duration(hours: 2)),
      );
      final byId = {for (final s in again.sets) s.id: s};
      expect(byId['3:1-10']!.isStarted, isFalse, reason: 'Āl ʿImrān is no longer claimed');
      expect(byId['3:1-10']!.priorKnowledge, isFalse);
      expect(byId['2:1-10']!.nextReviewAt, DateTime(2026, 9, 14), reason: 'schedule kept');
      expect(again.startingSet!.id, '2:201-210');

      // Days later, prior reviews that fell due meanwhile are spread again
      // from tomorrow instead of piling up.
      final later = PriorKnowledgeService.apply(
        allSets: again.sets,
        knownUpTo: {1: 7, 2: 200},
        settings: settings,
        now: wizardDay.add(const Duration(days: 3)),
      );
      expect({for (final s in later.sets) s.id: s}['2:1-10']!.nextReviewAt, DateTime(2026, 9, 17));
    });

    test('reach decisions: the starting surah is never asked; changed ranges are asked again', () {
      final d = PriorKnowledgeService.reconcileDecisions(
        previous: {3: ReachDecision.continueNew, 4: ReachDecision.repeatFirst},
        previousKnownUpTo: {2: 200, 3: 50, 4: 30},
        knownUpTo: {2: 200, 3: 60, 4: 30},
        startingSurahId: 2,
      );
      expect(d[2], ReachDecision.windowSeed);
      expect(d.containsKey(3), isFalse, reason: 'Āl ʿImrān changed from 50 to 60');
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
      await store.applyPriorKnowledge({1: 7, 2: 205, 3: 50});
      expect(store.priorKnowledge.knownUpTo, {1: 7, 2: 200, 3: 50}, reason: '205 snaps to 200');
      expect(store.statistics.memorizedVerses, 257);
      expect(store.statistics.memorizedSurahs, 1);
      expect(store.surahById(2).memorizedPercentage, closeTo(200 / 286, 0.001));
      expect(store.todayPlan.newTasks.single.set.id, '2:201-210');
      expect(store.pendingReachPrompt, isNull, reason: 'the starting surah is the window seed');
      expect(store.priorKnowledge.reachDecisions[2], ReachDecision.windowSeed);

      store = await loaded();
      expect(store.priorKnowledge.knownUpTo, {1: 7, 2: 200, 3: 50});
      expect(store.setById('2:191-200').priorKnowledge, isTrue);
      expect(store.setById('2:191-200').isMemorized, isTrue);

      final document = jsonDecode(jsonEncode(store.exportJson())) as Map<String, dynamic>;
      SharedPreferences.setMockInitialValues({});
      final other = await loaded();
      await other.importJson(document);
      expect(other.priorKnowledge.knownUpTo, {1: 7, 2: 200, 3: 50});
      expect(other.setById('1:1-7').priorKnowledge, isTrue);
    });

    test('reaching a surah with known ayat asks once; «repeat first» queues it at the window pace', () async {
      final store = await loaded();
      await store.applyPriorKnowledge({1: 7, 2: 280, 3: 50});
      expect(store.todayPlan.newTasks.single.set.id, '2:281-286');
      expect(store.pendingReachPrompt, isNull);
      await store.recordSession(surahId: 2, startVerse: 281, endVerse: 286, type: SessionType.newMemorization, quality: 0.9);

      await day(store, 14);
      expect(store.todayPlan.newTasks.single.set.id, '3:51-60', reason: 'the known part of Āl ʿImrān is skipped');
      expect(store.pendingReachPrompt, 3);

      await store.answerReachPrompt(3, repeatFirst: true);
      expect(store.pendingReachPrompt, isNull);
      expect(store.priorKnowledge.repeatQueue, ['3:1-10', '3:11-20', '3:21-30', '3:31-40', '3:41-50']);
      expect(store.todayPlan.newTasks, isEmpty, reason: 'new material pauses');
      expect(ids(store.todayPlan.recentTasks), containsAll(['3:1-10', '3:11-20']));
      expect(ids(store.todayPlan.recentTasks), isNot(contains('3:21-30')), reason: '20 ayat per day');
      expect(store.laneFor(store.setById('3:1-10')), SessionType.recentReview);

      final before = store.setById('3:1-10').nextReviewAt;
      await store.recordSession(surahId: 3, startVerse: 1, endVerse: 10, type: SessionType.recentReview, quality: 0.9);
      expect(store.setById('3:1-10').nextReviewAt, before, reason: 'a repeat does not advance SM-2');
      expect(store.todayPlan.recentTasks.firstWhere((t) => t.set.id == '3:1-10').done, isTrue);
      expect(ids(store.todayPlan.recentTasks), isNot(contains('3:21-30')), reason: 'the day stays as planned');
      await store.recordSession(surahId: 3, startVerse: 11, endVerse: 20, type: SessionType.recentReview, quality: 0.9);
      expect(store.todayPlan.newTasks, isEmpty);

      await day(store, 15);
      expect(store.priorKnowledge.repeatQueue, ['3:21-30', '3:31-40', '3:41-50']);
      expect(ids(store.todayPlan.recentTasks), containsAll(['3:21-30', '3:31-40']));
      expect(store.todayPlan.newTasks, isEmpty);
      // The week projection consumes the queue too.
      expect(ids(store.weekPlan[1].recentTasks), contains('3:41-50'));
      expect(ids(store.weekPlan[2].newTasks), ['3:51-60']);

      // Skip the repeat on the next days: the queue waits, nothing is lost.
      await day(store, 16);
      expect(store.priorKnowledge.repeatQueue, ['3:21-30', '3:31-40', '3:41-50']);
      for (final id in ['3:21-30', '3:31-40']) {
        final s = store.setById(id);
        await store.recordSession(surahId: 3, startVerse: s.startVerse, endVerse: s.endVerse, type: SessionType.recentReview, quality: 0.9);
      }
      await day(store, 17);
      expect(ids(store.todayPlan.recentTasks), contains('3:41-50'));
      await store.recordSession(surahId: 3, startVerse: 41, endVerse: 50, type: SessionType.recentReview, quality: 0.9);
      await day(store, 18);
      expect(store.priorKnowledge.isRepeating, isFalse);
      expect(store.todayPlan.newTasks.single.set.id, '3:51-60', reason: 'new material resumes');

      final reloaded = await loaded();
      expect(reloaded.priorKnowledge.reachDecisions[3], ReachDecision.repeatFirst);
    });

    test('«continue» skips the repeat; the known sets stay in the spaced cycle', () async {
      final store = await loaded();
      await store.applyPriorKnowledge({1: 7, 2: 280, 3: 50});
      await store.recordSession(surahId: 2, startVerse: 281, endVerse: 286, type: SessionType.newMemorization, quality: 0.9);
      await day(store, 14);
      expect(store.pendingReachPrompt, 3);
      await store.answerReachPrompt(3, repeatFirst: false);
      expect(store.pendingReachPrompt, isNull);
      expect(store.priorKnowledge.isRepeating, isFalse);
      expect(store.todayPlan.newTasks.single.set.id, '3:51-60');
      expect(store.setById('3:1-10').nextReviewAt, isNotNull);
      await day(store, 15);
      expect(store.pendingReachPrompt, isNull, reason: 'asked once');
    });

    test('correcting from settings: un-marked sets go back to not started, sessions stay', () async {
      final store = await loaded();
      await store.applyPriorKnowledge({1: 7, 2: 200, 3: 50});
      await store.recordSession(surahId: 2, startVerse: 201, endVerse: 210, type: SessionType.newMemorization, quality: 0.9);
      await store.applyPriorKnowledge({1: 7, 2: 150});
      expect(store.setById('3:1-10').isStarted, isFalse);
      expect(store.setById('2:191-200').isStarted, isFalse);
      expect(store.setById('2:141-150').isMemorized, isTrue);
      expect(store.setById('2:201-210').status, MemorizationStatus.inProgress, reason: 'app work is untouched');
      expect(store.sessions.length, 1);
      expect(store.allSets.firstWhere((s) => !s.isStarted).id, '2:151-160', reason: 'the starting point moved back');
      expect(store.weekPlan[1].newTasks.first.set.id, '2:151-160');
      expect(store.statistics.memorizedVerses, 157);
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
      await store.applyPriorKnowledge({1: 7, 2: 200});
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
