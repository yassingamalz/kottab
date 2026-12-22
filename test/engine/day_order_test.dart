// What the user does during a day, in any order, must not change what that day
// planned; and the history must agree with the plan on screen.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/daily_plan.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/services/memorization_rules.dart';
import 'package:kottab/services/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DateTime now;
  Future<AppStore> open() async {
    final s = AppStore(clock: () => now);
    await s.load();
    return s;
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 9, 13, 9);
  });

  Future<void> rec(AppStore s, PlannedTask t, {double q = 0.8}) => s.recordSession(
      surahId: t.surahId, startVerse: t.startVerse, endVerse: t.endVerse, type: t.lane, quality: q);
  Future<void> all(AppStore s) async {
    for (final t in s.todayPlan.allTasks.where((t) => !t.done).toList()) {
      now = now.add(const Duration(minutes: 5));
      await rec(s, t);
    }
  }
  Future<void> next(AppStore s, [int n = 1]) async {
    now = DateTime(now.year, now.month, now.day + n, 9);
    await s.refreshIfDayChanged();
  }
  int pendingNew(AppStore s) =>
      s.todayPlan.newTasks.where((t) => !t.done).fold(0, (a, t) => a + t.verseCount);

  test('ḥizb pace: a later surah recorded first leaves the day its own portion', () async {
    final s = await open();
    await s.updateSettings((c) => c.copyWith(paceUnit: PaceUnit.rub));
    await s.recordSession(surahId: 18, startVerse: 1, endVerse: 10, type: SessionType.newMemorization, quality: 0.8);
    expect(pendingNew(s), lessThan(60));
  });

  test('ḥizb pace: the second quarter recorded first brings no third', () async {
    final s = await open();
    await s.updateSettings((c) => c.copyWith(paceUnit: PaceUnit.rub, rubPerDay: 2));
    await all(s);
    await next(s);
    final before = [for (final t in s.todayPlan.newTasks) t.id];
    await rec(s, s.todayPlan.newTasks.last);
    final after = [for (final t in s.todayPlan.newTasks) t.id];
    expect(after, before);
  });

  test('the daily cap: recording old tasks in any order changes nothing else', () async {
    // exhaustive over break lengths: record each pending old set first
    final s = await open();
    final bad = <String>[];
    for (var d = 0; d < 110; d++) {
      await all(s);
      await next(s);
      if (d < 50 || d % 6 != 0) continue;
    for (var gap = 7; gap < 35; gap += 4) {
      final day = DateTime(now.year, now.month, now.day + gap);
      final plan = Scheduler.buildPlan(day: day, allSets: s.allSets, settings: s.settings);
      Set<String> ids(DailyPlan p) => {for (final t in p.oldTasks) for (final x in t.sets) x.id};
      final before = ids(plan);
      if (plan.deferredVerses == 0) continue;
      for (final t in plan.oldTasks) {
        final done = [
          for (final x in s.allSets)
            if (t.sets.any((y) => y.id == x.id))
              MemorizationRules.applySession(x, at: day.add(const Duration(hours: 9)), quality: .8, asOldReview: true, oldReviewCycleDays: 5)
            else x
        ];
        final after = ids(Scheduler.buildPlan(day: day, allSets: done, settings: s.settings));
        final lost = before.difference(after), more = after.difference(before);
        if (lost.isNotEmpty || more.isNotEmpty) bad.add('after $d days, gap $gap: record ${t.id} -> lost $lost gained $more');
      }
    }
    }
    expect(bad, isEmpty);
  });

  test('prior knowledge confirmed again keeps the review of today', () async {
    final s = await open();
    await s.applyPriorKnowledge({1: 7, 2: 74});
    final seed = s.todayPlan.recentTasks.single;
    await rec(s, seed);
    expect(s.todayPlan.recentTasks.every((t) => t.done), isTrue);
    now = now.add(const Duration(hours: 1));
    await s.applyPriorKnowledge({1: 7, 2: 74, 112: 4});
    expect(s.todayPlan.recentTasks.every((t) => t.done), isTrue,
        reason: 'reviewed an hour ago: ${s.setById(seed.sets.first.id).lastReviewAt}');
  });

  test('prior knowledge confirmed again keeps a running repeat', () async {
    final s = await open();
    await s.applyPriorKnowledge({3: 50});
    // reach Āl ʿImrān: everything before is started
    final sets = <VerseSet>[...QuranData.setsForSurah(1), ...QuranData.setsForSurah(2)];
    await s.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: .8);
    await s.recordSession(surahId: 2, startVerse: 1, endVerse: sets.last.endVerse, type: SessionType.newMemorization, quality: .8);
    await next(s);
    expect(s.pendingReachPrompt, 3);
    await s.answerReachPrompt(3, repeatFirst: true);
    final queue = s.priorKnowledge.repeatQueue.length;
    expect(queue, greaterThan(0));
    await s.applyPriorKnowledge(s.priorKnowledge.knownUpTo);
    expect(s.priorKnowledge.repeatQueue.length, queue, reason: 'asked again: ${s.pendingReachPrompt}');
  });

  test('a new daily amount updates the history of today', () async {
    final s = await open();
    await all(s);
    await s.updateSettings((c) => c.copyWith(dailyVerseTarget: 30));
    final snap = s.user.progressOn(DateTime(2026, 9, 13))!;
    expect('${snap.tasksDone}/${snap.tasksTotal}', '${s.todayPlan.doneTasks}/${s.todayPlan.totalTasks}');
  });

  test('a day skipped during a repeat keeps the tasks it had', () async {
    final s = await open();
    await s.applyPriorKnowledge({3: 50});
    await s.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: .8);
    await s.recordSession(surahId: 2, startVerse: 1, endVerse: 286, type: SessionType.newMemorization, quality: .8);
    await next(s);
    await s.answerReachPrompt(3, repeatFirst: true);
    final planned = s.todayPlan.totalTasks;
    now = DateTime(2026, 9, 15, 9);
    await s.refreshIfDayChanged();
    expect(s.user.progressOn(DateTime(2026, 9, 14))!.tasksTotal, planned);
  });

  test('a setting changed after midnight closes the skipped days first', () async {
    final s = await open();
    await all(s); // Sunday
    now = DateTime(2026, 9, 15, 0, 10); // Tuesday, Monday skipped, app stayed in front
    await s.updateSettings((c) => c.copyWith(dailyVerseTarget: 11));
    await s.refreshIfDayChanged(); // what resume does
    await all(s);
    final again = await open();
    expect(again.user.progressOn(DateTime(2026, 9, 14)), isNotNull, reason: 'Monday was skipped');
  });

  test('an old backup closes the days since then', () async {
    final s = await open();
    await all(s);
    final doc = jsonDecode(jsonEncode(s.exportJson())) as Map<String, dynamic>;
    now = DateTime(2026, 9, 17, 9);
    SharedPreferences.setMockInitialValues({});
    final t = await open();
    await t.importJson(doc);
    await all(t);
    final u = await open();
    expect(u.user.progressOn(DateTime(2026, 9, 15)), isNotNull);
  });

  test('badges unlocked by prior knowledge keep their date', () async {
    final s = await open();
    await s.applyPriorKnowledge({for (var i = 1; i <= 114; i++) i: QuranData.getSurahById(i).verseCount});
    final d1 = s.achievements.firstWhere((a) => a.id == 'juz_15_any').unlockedAt;
    await next(s, 3);
    final again = await open();
    expect(again.achievements.firstWhere((a) => a.id == 'juz_15_any').unlockedAt, d1);
  });

  test('those badges are announced with the next session', () async {
    final s = await open();
    await s.applyPriorKnowledge({1: 7});
    Future<List<String>> record() async => [
          for (final a in (await s.recordSession(
                  surahId: 112, startVerse: 1, endVerse: 4, type: SessionType.newMemorization, quality: .8))
              .newlyUnlocked)
            a.id
        ];
    expect(await record(), contains('prior_start'));
    expect(await record(), isEmpty);
  });

  test('prior knowledge confirmed again leaves a forgotten set forgotten', () async {
    final s = await open();
    await s.applyPriorKnowledge({1: 7, 2: 286});
    await next(s);
    final old = s.todayPlan.oldTasks.first;
    await rec(s, old, q: 0.2); // forgotten
    expect(s.setById(old.sets.first.id).isMemorized, isFalse);
    await next(s);
    await s.applyPriorKnowledge({1: 7, 2: 286, 112: 4});
    expect(s.setById(old.sets.first.id).isMemorized, isFalse, reason: 'the lapse is silently erased');
  });

  test('a surah marked by mistake and unmarked gets its progress back, also after a restart', () async {
    var s = await open();
    await all(s);
    await next(s);
    await all(s);
    final before = s.setById('1:1-7').toJson();
    expect(before['sessionCount'], 2);
    await s.applyPriorKnowledge({1: 7});
    expect(s.setById('1:1-7').isMemorized, isTrue);
    s = await open();
    await s.applyPriorKnowledge({});
    expect(s.setById('1:1-7').toJson(), before);
  });

  test('a surah never touched in the app goes back to not started', () async {
    final s = await open();
    await s.applyPriorKnowledge({112: 4});
    await s.applyPriorKnowledge({});
    expect(s.setById('112:1-4').isStarted, isFalse);
  });
}
