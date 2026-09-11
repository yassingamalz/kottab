import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/app_repository.dart';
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
    expect(store.allSets.length, 798);
    expect(store.todayPlan.newTasks.single.set.id, '1:1-7');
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
    await store.recordSession(surahId: 2, startVerse: 1, endVerse: 10, type: SessionType.newMemorization, quality: 1.0);
    final r = await store.recordSession(surahId: 2, startVerse: 3, endVerse: 8, type: SessionType.recentReview, quality: 1.0);
    expect(r.session.startVerse, 1);
    expect(r.session.endVerse, 10);
    expect(r.session.setIds, ['2:1-10']);
    expect(store.allSets.where((s) => s.isStarted).length, 1);
    expect(store.statistics.inProgressVerses, 10);
    expect(store.setById('2:1-10').sessionCount, 2);
  });

  test('a session over several sets records each set once', () async {
    final store = await loaded();
    final r = await store.recordSession(surahId: 2, startVerse: 1, endVerse: 25, type: SessionType.newMemorization, quality: 0.9);
    expect(r.session.setIds, ['2:1-10', '2:11-20', '2:21-30']); // 25 snaps out to 30
    expect(r.updatedSets.length, 3);
    expect(store.statistics.inProgressVerses, 30);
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
      expect(store.todayPlan.recentTasks.single.set.id, '1:1-7');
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
    await store.recordSession(surahId: 2, startVerse: 1, endVerse: 10, type: SessionType.newMemorization, quality: 0.9);
    expect(store.statistics.currentStreak, 1);
    expect(store.statistics.daysActive, 1);
    now = DateTime(2026, 9, 2, 9);
    store.refreshIfDayChanged();
    expect(store.statistics.currentStreak, 1, reason: 'yesterday\'s streak carries into today until the day is over');
    await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.recentReview, quality: 0.9);
    await store.recordSession(surahId: 2, startVerse: 1, endVerse: 10, type: SessionType.recentReview, quality: 0.9);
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
    await store.recordSession(surahId: 2, startVerse: 1, endVerse: 10, type: SessionType.newMemorization, quality: 0.9);
    for (var i = 0; i < 3; i++) {
      await store.recordSession(surahId: 2, startVerse: 1, endVerse: 10, type: SessionType.recentReview, quality: 0.9);
    }
    expect(store.statistics.mostReviewedSetLabel, 'البقرة 1-10');
    expect(store.statistics.mostReviewedSetCount, 3);
    expect(store.statistics.totalReviews, 3);
    expect(store.statistics.sessionsByWeekday[now.weekday], 5);
  });

  test('dailyVerseTarget changes the amount of new material planned', () async {
    final store = await loaded();
    await store.updateSettings((s) => s.copyWith(dailyVerseTarget: 30));
    expect(store.todayPlan.newTasks.map((t) => t.set.id), ['1:1-7', '2:1-10', '2:11-20']);
    final reloaded = await loaded();
    expect(reloaded.settings.dailyVerseTarget, 30);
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
    await store.recordSession(surahId: 2, startVerse: 1, endVerse: 10, type: SessionType.newMemorization, quality: 0.8);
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
    expect(store.setById('2:1-10').status, MemorizationStatus.inProgress);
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
