import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/app_repository.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime now;
  AppStore newStore() => AppStore(repository: AppRepository(), clock: () => now);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 9, 1, 9);
  });

  Future<AppStore> loaded() async {
    final s = newStore();
    await s.load();
    return s;
  }

  test('load on a fresh install', () async {
    final store = await loaded();
    expect(store.isLoaded, isTrue);
    expect(store.isFirstTime, isTrue);
    expect(store.allSets.length, 887);
    expect(store.todayPlan.newTasks.single.id, '1:1-7');
    expect(store.statistics.memorizedVerses, 0);
  });

  test('a recorded session survives a full reload (SM-2 state, history, notes)', () async {
    var store = await loaded();
    final result = await store.recordSession(
      surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: 0.8, notes: 'أول جلسة',
    );
    expect(result.session.setIds, ['1:1-7']);

    store = await loaded();
    final set = store.setById('1:1-7');
    expect(set.status, MemorizationStatus.inProgress);
    expect(set.startedAt, now);
    expect(set.lastReviewAt, now);
    expect(set.sessionCount, 1);
    expect(store.sessions.single.notes, 'أول جلسة');
    expect(store.todayPlan.newTasks.single.done, isTrue);
  });

  test('ranges snap to set boundaries — no ad-hoc sets, no double counting', () async {
    final store = await loaded();
    await store.recordSession(surahId: 2, startVerse: 1, endVerse: 9, type: SessionType.newMemorization, quality: 1.0);
    final r = await store.recordSession(surahId: 2, startVerse: 3, endVerse: 8, type: SessionType.recentReview, quality: 1.0);
    expect(r.session.startVerse, 1);
    expect(r.session.endVerse, 9);
    expect(r.session.setIds, ['2:1-9']);
    expect(store.allSets.where((s) => s.isStarted).length, 1);
    expect(store.statistics.inProgressVerses, 9);
    expect(store.setById('2:1-9').sessionCount, 2);
  });

  test('a session over several sets records each set once', () async {
    final store = await loaded();
    final r = await store.recordSession(surahId: 2, startVerse: 1, endVerse: 20, type: SessionType.newMemorization, quality: 0.9);
    expect(r.session.setIds, ['2:1-9', '2:10-17', '2:18-25']); // 20 snaps out to 25
    expect(r.updatedSets.length, 3);
    expect(store.statistics.inProgressVerses, 25);
    expect(store.sessions.length, 1);
  });

  test('type is stored on the session; lanes come from the engine', () async {
    final store = await loaded();
    final r = await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.oldReview, quality: 0.9);
    expect(r.session.type, SessionType.oldReview);
    expect(store.setById('1:1-7').status, MemorizationStatus.inProgress);
    expect(store.setById('1:1-7').nextReviewAt, isNull, reason: 'a fresh set is never scheduled as old');
  });

  test('graduation after three good reviews and the plan across days', () async {
    final store = await loaded();
    await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: 0.9);
    for (var d = 2; d <= 4; d++) {
      now = DateTime(2026, 9, d, 9);
      store.refreshIfDayChanged();
      expect(store.todayPlan.recentTasks.single.id, '1:1-7');
      expect(store.todayPlan.recentTasks.single.done, isFalse);
      final r = await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.recentReview, quality: 0.9);
      expect(store.todayPlan.recentTasks.single.done, isTrue);
      if (d == 4) {
        expect(r.newlyMemorized.map((s) => s.id), ['1:1-7']);
        expect(r.newlyUnlocked.map((a) => a.id), contains('fatiha'));
      }
    }
    expect(store.setById('1:1-7').isMemorized, isTrue);
    expect(store.statistics.memorizedVerses, 7);
    expect(store.statistics.memorizedSurahs, 1);
    expect(store.surahById(1).isMemorized, isTrue);
  });

  test('streak counts days, not sessions; daysActive counts the first day', () async {
    final store = await loaded();
    await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: 0.9);
    await store.recordSession(surahId: 2, startVerse: 1, endVerse: 9, type: SessionType.newMemorization, quality: 0.9);
    expect(store.statistics.currentStreak, 1);
    expect(store.statistics.daysActive, 1);
    now = DateTime(2026, 9, 2, 9);
    store.refreshIfDayChanged();
    expect(store.statistics.currentStreak, 1, reason: 'yesterday\'s streak carries into today until the day is over');
    await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.recentReview, quality: 0.9);
    await store.recordSession(surahId: 2, startVerse: 1, endVerse: 9, type: SessionType.recentReview, quality: 0.9);
    expect(store.statistics.currentStreak, 2);
    expect(store.statistics.longestStreak, 2);
    expect(store.statistics.daysActive, 2);
    now = DateTime(2026, 9, 5, 9);
    store.refreshIfDayChanged();
    expect(store.statistics.currentStreak, 0);
    expect(store.statistics.longestStreak, 2);
  });

  test('mostReviewedSet and weekday pattern follow the log', () async {
    final store = await loaded();
    await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: 0.9);
    await store.recordSession(surahId: 2, startVerse: 1, endVerse: 9, type: SessionType.newMemorization, quality: 0.9);
    for (var i = 0; i < 3; i++) {
      await store.recordSession(surahId: 2, startVerse: 1, endVerse: 9, type: SessionType.recentReview, quality: 0.9);
    }
    expect(store.statistics.mostReviewedSetLabel, 'البقرة 1-9');
    expect(store.statistics.mostReviewedSetCount, 3);
    expect(store.statistics.totalReviews, 3);
    expect(store.statistics.sessionsByWeekday[now.weekday], 5);
  });

  test('dailyVerseTarget changes the amount of new material planned', () async {
    final store = await loaded();
    await store.updateSettings((s) => s.copyWith(dailyVerseTarget: 30));
    expect(store.todayPlan.newTasks.map((t) => t.id), ['1:1-7', '2:1-25']);
    final reloaded = await loaded();
    expect(reloaded.settings.dailyVerseTarget, 30);
  });

  test("recording the day's new set first keeps the planned reviews and their lanes", () async {
    // The phone test of Sept 13–16: Fatiha, then one Baqarah set per day.
    final store = await loaded();
    Future<void> day(int d, List<(int, int, int, SessionType)> sessions) async {
      now = DateTime(2026, 9, d, 9);
      store.refreshIfDayChanged();
      for (final (surah, start, end, type) in sessions) {
        await store.recordSession(surahId: surah, startVerse: start, endVerse: end, type: type, quality: 0.8);
      }
    }

    await day(13, [(1, 1, 7, SessionType.newMemorization)]);
    await day(14, [(2, 1, 9, SessionType.newMemorization), (1, 1, 7, SessionType.recentReview)]);
    await day(15, [
      (1, 1, 7, SessionType.recentReview),
      (2, 1, 9, SessionType.recentReview),
      (2, 10, 17, SessionType.newMemorization),
    ]);
    // Day 15: Fatiha was reviewed as recent; recording the new set afterwards
    // must not move it to the old lane (purple) nor start its SM-2 schedule.
    expect(store.todayPlan.oldTasks, isEmpty);
    expect(store.todayPlan.recentTasks.map((t) => t.id), ['1:1-7', '2:1-9']);
    expect(store.todayPlan.isComplete, isTrue);
    expect(store.setById('1:1-7').nextReviewAt, isNull);

    // Day 16 morning: 18-25 new; Fatiha and 1-17 (one task) recent.
    now = DateTime(2026, 9, 16, 9);
    store.refreshIfDayChanged();
    expect(store.todayPlan.recentTasks.map((t) => t.id), ['1:1-7', '2:1-17']);
    expect(store.laneFor(store.setById('2:1-9')), SessionType.recentReview);

    // The new set is recorded first: nothing disappears, nothing is done yet.
    await store.recordSession(surahId: 2, startVerse: 18, endVerse: 25, type: SessionType.newMemorization, quality: 0.8);
    expect(store.todayPlan.totalTasks, 3);
    expect(store.todayPlan.recentTasks.map((t) => t.id), ['1:1-7', '2:1-17']);
    expect(store.todayPlan.doneTasks, 1);
    expect(store.todayPlan.isComplete, isFalse);
    expect(store.laneFor(store.setById('2:1-9')), SessionType.recentReview);
    expect(store.laneFor(store.setById('2:18-25')), SessionType.newMemorization);

    // The Baqarah task is then reviewed as one session over its two sets:
    // applied as a recent review (streak only), and the stored daily
    // progress counts all three tasks.
    final r = await store.recordSession(surahId: 2, startVerse: 1, endVerse: 17, type: SessionType.recentReview, quality: 0.8);
    expect(r.session.setIds, ['2:1-9', '2:10-17']);
    final set = store.setById('2:1-9');
    expect(set.nextReviewAt, isNull);
    expect(set.successStreak, 2);
    expect(store.setById('2:10-17').successStreak, 1);
    expect(store.user.progressOn(now)!.tasksTotal, 3);
    expect(store.user.progressOn(now)!.tasksDone, 2);

    // Day 17: Fatiha has left the window and is due 5 days after its last
    // review (day 15); the three Baqarah sets are one recent task.
    now = DateTime(2026, 9, 17, 9);
    store.refreshIfDayChanged();
    expect(store.todayPlan.recentTasks.map((t) => t.id), ['2:1-25']);
    expect(store.laneFor(store.setById('1:1-7')), SessionType.oldReview);
    expect(store.todayPlan.oldTasks, isEmpty);
    now = DateTime(2026, 9, 20, 9);
    store.refreshIfDayChanged();
    expect(store.todayPlan.oldTasks.map((t) => t.id), ['1:1-7']);
  });

  test('a second session on a set started today is not an old review', () async {
    final store = await loaded();
    await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: 0.9);
    await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.recentReview, quality: 0.9);
    expect(store.setById('1:1-7').nextReviewAt, isNull);
    expect(store.setById('1:1-7').repetitionCount, 0);
    expect(store.laneFor(store.setById('1:1-7')), SessionType.newMemorization);
    expect(store.todayPlan.newTasks.single.done, isTrue);
    expect(store.todayPlan.recentTasks, isEmpty);
  });

  test('skipped days are recorded as 0 of N in the history and survive a reload', () async {
    var store = await loaded();
    await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: 0.9);
    now = DateTime(2026, 9, 2, 9);
    await store.refreshIfDayChanged();
    await store.recordSession(surahId: 2, startVerse: 1, endVerse: 9, type: SessionType.newMemorization, quality: 0.9);
    await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.recentReview, quality: 0.9);

    // Sept 3 and 4 go by without opening the app; back on Sept 5.
    now = DateTime(2026, 9, 5, 9);
    await store.refreshIfDayChanged();
    for (final d in [3, 4]) {
      final p = store.user.progressOn(DateTime(2026, 9, d));
      expect(p, isNotNull, reason: 'Sept $d must keep its planned tasks');
      expect(p!.tasksDone, 0);
      expect(p.tasksTotal, 3, reason: 'new 2:10-17 + recent 1:1-7 and 2:1-9');
      expect(p.versesCovered, 0);
      expect(p.progress, 0.0);
    }
    expect(store.user.progressOn(DateTime(2026, 9, 5)), isNull, reason: 'today is not closed yet');
    expect(store.user.progressOn(DateTime(2026, 9, 2))!.tasksDone, 2, reason: 'real snapshots are untouched');

    // The schedule itself carried over: today's plan is what Sept 3 had.
    expect(store.todayPlan.newTasks.single.id, '2:10-17');
    expect(store.todayPlan.recentTasks.map((t) => t.id), ['1:1-7', '2:1-9']);

    // Persisted, and idempotent.
    store = await loaded();
    expect(store.user.progressOn(DateTime(2026, 9, 3))!.tasksTotal, 3);
    final before = store.user.dailyProgress.length;
    await store.refreshIfDayChanged();
    expect(store.user.dailyProgress.length, before);
  });

  test('a session recorded after midnight with the app still open closes the skipped days first', () async {
    final store = await loaded();
    await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: 0.9);
    now = DateTime(2026, 9, 3, 0, 30); // no resume, no refresh: straight to recording
    await store.recordSession(surahId: 2, startVerse: 1, endVerse: 9, type: SessionType.newMemorization, quality: 0.9);
    final skipped = store.user.progressOn(DateTime(2026, 9, 2))!;
    expect(skipped.tasksDone, 0);
    expect(skipped.tasksTotal, 2, reason: 'Sept 2 had 2:1-9 new + 1:1-7 recent');
    final today = store.user.progressOn(DateTime(2026, 9, 3))!;
    expect(today.tasksDone, 1);
    expect(today.tasksTotal, 2);
  });

  test('history backfill is limited to the shown 14 days and needs prior activity', () async {
    var store = await loaded();
    now = DateTime(2026, 9, 10, 9);
    await store.refreshIfDayChanged();
    expect(store.user.dailyProgress, isEmpty, reason: 'nothing recorded yet: nothing to close');

    now = DateTime(2026, 9, 1, 9);
    store = await loaded();
    await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: 0.9);
    now = DateTime(2026, 10, 15, 9); // away for six weeks
    await store.refreshIfDayChanged();
    final closed = store.user.dailyProgress.where((p) => p.tasksDone == 0).toList();
    expect(closed.length, AppStore.historyDays);
    expect(closed.first.date, DateTime(2026, 10, 1));
    expect(closed.last.date, DateTime(2026, 10, 14));
    expect(closed.every((p) => p.tasksTotal > 0), isTrue);
  });

  test('the pace persists across a reload and defaults to ayat for old documents', () async {
    var store = await loaded();
    expect(store.settings.paceUnit, PaceUnit.ayat);
    expect(store.settings.paceLabel, '١٠ آيات يوميًا');
    await store.updateSettings((s) => s.copyWith(paceUnit: PaceUnit.rub, rubPerDay: 2));
    expect(store.todayPlan.newTasks.length, greaterThan(1));
    store = await loaded();
    expect(store.settings.paceUnit, PaceUnit.rub);
    expect(store.settings.rubPerDay, 2);
    expect(store.settings.paceLabel, 'نصف حزب يوميًا');
    expect(store.settings.copyWith(rubPerDay: 9).rubPerDay, 4, reason: 'clamped to a whole ḥizb');
    expect(store.settings.reviewWindowRubs, 1, reason: 'default for an old document');
    expect(store.settings.reviewWindowLabel, 'ربع حزب');
    await store.updateSettings((s) => s.copyWith(reviewWindowRubs: 3));
    store = await loaded();
    expect(store.settings.reviewWindowRubs, 3);
    expect(store.settings.reviewWindowLabel, 'ثلاثة أرباع حزب');
  });

  test('memorization days persist, default to every day and are spelled out', () async {
    var store = await loaded();
    expect(store.settings.memorizationDays, AppSettings.allWeekdays);
    expect(store.settings.memorizesEveryDay, isTrue);
    await store.updateSettings((s) => s.copyWith(memorizationDays: {DateTime.saturday, DateTime.monday, DateTime.wednesday, 9}));
    store = await loaded();
    expect(store.settings.memorizationDays, {DateTime.saturday, DateTime.monday, DateTime.wednesday}, reason: 'bogus weekday dropped');
    expect(store.settings.paceLabel, '١٠ آيات في ٣ أيام أسبوعيًا');
    // Sept 1, 2026 is a Tuesday: no new material today, Al-Fatiha waits for Wednesday.
    expect(store.todayPlan.newTasks, isEmpty);
    expect(store.weekPlan[1].newTasks.map((t) => t.id), ['1:1-7']);
    await store.updateSettings((s) => s.copyWith(memorizationDays: {}));
    expect(store.settings.paceLabel, 'مراجعة فقط، بلا حفظ جديد');
    expect(store.weekPlan.every((d) => d.newTasks.isEmpty), isTrue);
  });

  test('stored sets of an older division are carried over on load', () async {
    SharedPreferences.setMockInitialValues({
      AppRepository.keySets: jsonEncode({
        '2:21-30': VerseSet.fresh(surahId: 2, startVerse: 21, endVerse: 30)
            .copyWith(status: MemorizationStatus.memorized, startedAt: DateTime(2026, 8, 1), successStreak: 3)
            .toJson(),
      }),
    });
    final store = await loaded();
    expect(store.setById('2:18-25').isMemorized, isTrue);
    expect(store.setById('2:26-34').isMemorized, isTrue);
    expect(store.setById('2:10-17').isStarted, isFalse);
    expect(store.statistics.memorizedVerses, 17);
  });

  test('daily progress snapshot reflects plan completion', () async {
    final store = await loaded();
    expect(store.user.progressOn(now), isNull);
    await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: 0.9);
    final snap = store.user.progressOn(now)!;
    expect(snap.tasksDone, 1);
    expect(snap.tasksTotal, 1);
    expect(snap.versesCovered, 7);
    expect(snap.progress, 1.0);
  });

  test('reset removes everything, including in-progress state', () async {
    final store = await loaded();
    await store.recordSession(surahId: 2, startVerse: 1, endVerse: 9, type: SessionType.newMemorization, quality: 0.8);
    await store.resetAll();
    expect(store.isFirstTime, isTrue);
    expect(store.allSets.where((s) => s.isStarted), isEmpty);
    final prefs = await SharedPreferences.getInstance();
    final leftovers = prefs.getKeys().where((k) => k.contains('progress') || k.contains('sessions')).toList();
    expect(prefs.getString(AppRepository.keySets), anyOf(isNull, '{}'));
    expect(leftovers, isEmpty);
  });

  test('export → import round trip restores the same state', () async {
    final store = await loaded();
    await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: 0.9, notes: 'n');
    await store.updateSettings((s) => s.copyWith(dailyVerseTarget: 12));
    await store.setUserName('ياسين');
    final document = jsonDecode(jsonEncode(store.exportJson())) as Map<String, dynamic>;

    SharedPreferences.setMockInitialValues({});
    final other = await loaded();
    await other.importJson(document);
    expect(other.user.name, 'ياسين');
    expect(other.settings.dailyVerseTarget, 12);
    expect(other.setById('1:1-7').status, MemorizationStatus.inProgress);
    expect(other.sessions.single.notes, 'n');
    final reloaded = await loaded();
    expect(reloaded.sessions.length, 1);
  });

  test('import rejects foreign documents', () async {
    final store = await loaded();
    expect(() => store.importJson({'hello': 'world'}), throwsA(isA<ImportFormatException>()));
  });

  test('legacy (pre-1.0) storage is migrated once', () async {
    SharedPreferences.setMockInitialValues({
      'user_data': jsonEncode({
        'id': 'legacy',
        'name': 'قديم',
        'streak': 3,
        'lastActivity': '2025-05-16T10:00:00.000',
        'settings': {'dailyVerseTarget': 15, 'reviewSetSize': 30, 'oldReviewCycle': 7, 'theme': 'dark'},
        'dailyProgress': [],
      }),
      'memorized_sets': ['1:1-7'],
      'in_progress_sets': ['2:1-10'],
      'progress_2:1-10': 0.7,
    });
    final store = await loaded();
    expect(store.user.name, 'قديم');
    expect(store.settings.dailyVerseTarget, 15);
    expect(store.settings.reviewWindowVerses, 30);
    expect(store.settings.oldReviewCycleDays, 7);
    expect(store.setById('1:1-7').isMemorized, isTrue);
    // The legacy 10-ayah set lands on the sets it overlaps in today's division.
    expect(store.setById('2:1-9').status, MemorizationStatus.inProgress);
    expect(store.setById('2:10-17').status, MemorizationStatus.inProgress);
    expect(store.setById('2:18-25').isStarted, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('memorized_sets'), isFalse);
    expect(prefs.containsKey('progress_2:1-10'), isFalse);
  });

  test('achievements unlock once and keep their date', () async {
    final store = await loaded();
    expect(store.achievements.every((a) => !a.isUnlocked), isTrue);
    final r = await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: 0.9);
    expect(r.newlyUnlocked.map((a) => a.id), ['first_session']);
    final r2 = await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.recentReview, quality: 0.9);
    expect(r2.newlyUnlocked, isEmpty);
    final reloaded = await loaded();
    expect(reloaded.achievements.firstWhere((a) => a.id == 'first_session').unlockedAt, now);
  });
}
