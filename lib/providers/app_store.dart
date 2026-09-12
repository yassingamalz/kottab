import 'package:flutter/foundation.dart';
import 'package:kottab/data/app_repository.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/achievement.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/daily_plan.dart';
import 'package:kottab/models/memorization_session.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/statistics_model.dart';
import 'package:kottab/models/surah_model.dart';
import 'package:kottab/models/user_model.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/services/achievement_service.dart';
import 'package:kottab/services/memorization_rules.dart';
import 'package:kottab/services/scheduler.dart';
import 'package:kottab/services/statistics_service.dart';
import 'package:kottab/utils/app_logger.dart';
import 'package:kottab/utils/haptics.dart';

/// Outcome of [AppStore.recordSession].
class RecordResult {
  final MemorizationSession session;
  final List<VerseSet> updatedSets;
  final List<VerseSet> newlyMemorized;
  final List<Achievement> newlyUnlocked;
  final bool planCompleted;

  const RecordResult({
    required this.session,
    required this.updatedSets,
    required this.newlyMemorized,
    required this.newlyUnlocked,
    required this.planCompleted,
  });
}

/// Single source of truth for all persisted state and everything derived
/// from it (surahs with state, today's plan, week projection, statistics,
/// achievements). Screens listen to this (through thin providers) and never
/// have to trigger refreshes themselves.
class AppStore extends ChangeNotifier {
  AppStore({AppRepository? repository, DateTime Function()? clock})
      : repository = repository ?? AppRepository(),
        _clock = clock ?? DateTime.now;

  final AppRepository repository;
  final DateTime Function() _clock;

  DateTime get now => _clock();

  bool _isLoaded = false;
  bool _isLoading = false;
  Object? _loadError;

  bool get isLoaded => _isLoaded;
  bool get isLoading => _isLoading;
  Object? get loadError => _loadError;

  User _user = User.create();
  AppSettings _settings = const AppSettings();
  Map<String, VerseSet> _sets = {};
  List<MemorizationSession> _sessions = [];
  Map<String, DateTime> _unlockedAt = {};

  // Derived.
  List<VerseSet> _allSets = const [];
  List<Surah> _surahs = const [];
  DailyPlan _todayPlan = DailyPlan(date: DateTime.now());
  List<DailyPlan> _weekPlan = const [];
  Statistics _stats = const Statistics();
  List<Achievement> _achievements = const [];
  DateTime _derivedFor = DateTime(2000);

  User get user => _user;
  AppSettings get settings => _settings;
  List<MemorizationSession> get sessions => List.unmodifiable(_sessions);

  /// Every verse set of the Quran in mushaf order, with state applied.
  List<VerseSet> get allSets => _allSets;
  List<Surah> get surahs => _surahs;
  DailyPlan get todayPlan => _todayPlan;
  List<DailyPlan> get weekPlan => _weekPlan;
  Statistics get statistics => _stats;
  List<Achievement> get achievements => _achievements;

  bool get isFirstTime => _sessions.isEmpty;

  /// Sessions newest first.
  List<MemorizationSession> get recentSessions =>
      _sessions.reversed.toList(growable: false);

  Surah surahById(int id) => _surahs[id - 1];

  VerseSet setById(String id) {
    final stored = _sets[id];
    if (stored != null) return stored;
    final fresh = QuranData.findSet(id);
    if (fresh == null) throw ArgumentError.value(id, 'id', 'Unknown verse set');
    return fresh;
  }

  /// The lane [set] is in today (matches today's plan and the session modal).
  SessionType laneFor(VerseSet set) => Scheduler.laneFor(set, _allSets, _settings, now);

  // ---------------------------------------------------------------- load

  Future<void> load() async {
    if (_isLoading) return;
    _isLoading = true;
    _loadError = null;
    notifyListeners();
    try {
      final snapshot = await repository.load(now: now);
      _apply(snapshot);
      if (_recordMissedDays(now)) await repository.saveUser(_user);
      _isLoaded = true;
    } catch (e, st) {
      AppLogger.e('Failed to load app data', error: e, stackTrace: st);
      _loadError = e;
      _apply(AppSnapshot(
        user: User.create(now: now),
        settings: const AppSettings(),
        sets: {},
        sessions: const [],
        achievementsUnlockedAt: {},
      ));
      _isLoaded = true;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _apply(AppSnapshot s) {
    _user = s.user;
    _settings = s.settings;
    Haptics.enabled = _settings.hapticsEnabled;
    _sets = Map.of(s.sets);
    _sessions = List.of(s.sessions);
    _unlockedAt = Map.of(s.achievementsUnlockedAt);
    _recomputeDerived();
  }

  AppSnapshot get snapshot => AppSnapshot(
        user: _user,
        settings: _settings,
        sets: Map.unmodifiable(_sets),
        sessions: List.unmodifiable(_sessions),
        achievementsUnlockedAt: Map.unmodifiable(_unlockedAt),
      );

  /// Days of history the UI shows (weekly rings, 14-day list).
  static const int historyDays = 14;

  /// Recomputes the plan when the calendar day has changed (call on resume)
  /// and writes the days that went by without a session into the history.
  Future<void> refreshIfDayChanged() async {
    if (!_isLoaded) return;
    if (MemorizationRules.isSameDay(_derivedFor, now)) return;
    _recomputeDerived();
    if (_recordMissedDays(now)) await repository.saveUser(_user);
    notifyListeners();
  }

  /// Gives every day since the last recorded activity that has no snapshot
  /// yet a "0 of N" entry (within [historyDays]), so a skipped day keeps the
  /// tasks that were planned for it instead of looking like a day with
  /// nothing planned. The plan of such a day is rebuilt exactly from the
  /// current state: no session has changed a set since then.
  bool _recordMissedDays(DateTime today) {
    final end = MemorizationRules.dateOnly(today);
    DateTime? last;
    for (final s in _sessions) {
      final d = MemorizationRules.dateOnly(s.date);
      if (last == null || d.isAfter(last)) last = d;
    }
    for (final p in _user.dailyProgress) {
      final d = MemorizationRules.dateOnly(p.date);
      if (last == null || d.isAfter(last)) last = d;
    }
    if (last == null) return false;

    var day = MemorizationRules.addDays(last, 1);
    final floor = MemorizationRules.addDays(end, -historyDays);
    if (day.isBefore(floor)) day = floor;
    var changed = false;
    while (day.isBefore(end)) {
      if (_user.progressOn(day) == null) {
        final plan = Scheduler.buildPlan(day: day, allSets: _allSets, settings: _settings);
        if (plan.totalTasks > 0) {
          _user = _user.withDailyProgress(DailyProgress(
            date: day,
            tasksDone: 0,
            tasksTotal: plan.totalTasks,
            versesCovered: 0,
          ));
          changed = true;
        }
      }
      day = MemorizationRules.addDays(day, 1);
    }
    return changed;
  }

  void _recomputeDerived() {
    final today = now;
    _derivedFor = today;
    _allSets = [
      for (final fresh in QuranData.allSets()) _sets[fresh.id] ?? fresh,
    ];
    final byId = {for (final s in _allSets) s.id: s};
    _surahs = [
      for (final surah in QuranData.getAllSurahs())
        surah.copyWith(verseSets: [
          for (final fresh in QuranData.setsForSurah(surah.id)) byId[fresh.id]!,
        ]),
    ];
    _todayPlan = Scheduler.buildPlan(day: today, allSets: _allSets, settings: _settings);
    _weekPlan = Scheduler.buildWeek(today: today, allSets: _allSets, settings: _settings);
    _stats = StatisticsService.compute(surahs: _surahs, sessions: _sessions, now: today);
    _achievements = AchievementService.evaluate(
      stats: _stats,
      surahs: _surahs,
      unlockedAt: _unlockedAt,
      now: today,
    );
  }

  // -------------------------------------------------------------- record

  /// Records one sitting over `[startVerse, endVerse]` of [surahId]. The
  /// range is snapped outward to set boundaries and every covered set is
  /// updated with the same quality.
  Future<RecordResult> recordSession({
    required int surahId,
    required int startVerse,
    required int endVerse,
    required SessionType type,
    required double quality,
    String notes = '',
  }) async {
    if (!QuranData.isValidSurahId(surahId)) {
      throw ArgumentError.value(surahId, 'surahId');
    }
    if (quality < 0 || quality > 1) {
      throw ArgumentError.value(quality, 'quality', 'must be 0..1');
    }
    final at = now;
    if (!MemorizationRules.isSameDay(_derivedFor, at)) {
      // The app stayed open across midnight: close the days that went by
      // before this session is applied (the user is saved below anyway).
      _recomputeDerived();
      _recordMissedDays(at);
    }
    final range = QuranData.snapRange(surahId, startVerse, endVerse);
    final covered = QuranData.setsInRange(surahId, range.start, range.end);
    if (covered.isEmpty) {
      throw ArgumentError('Range $startVerse-$endVerse covers no verse set');
    }

    final updated = <VerseSet>[];
    final newlyMemorized = <VerseSet>[];
    for (final fresh in covered) {
      final current = _sets[fresh.id] ?? fresh;
      // The engine follows the lane today's plan shows for the set, whatever
      // label the user picked and whatever was recorded earlier today.
      final lane = Scheduler.laneFor(current, _allSets, _settings, at);
      final next = MemorizationRules.applySession(
        current,
        at: at,
        quality: quality,
        asOldReview: lane == SessionType.oldReview,
        oldReviewCycleDays: _settings.oldReviewCycleDays,
      );
      _sets[fresh.id] = next;
      updated.add(next);
      if (!current.isMemorized && next.isMemorized) newlyMemorized.add(next);
    }

    final session = MemorizationSession(
      id: '${at.microsecondsSinceEpoch}-$surahId-${range.start}',
      date: at,
      surahId: surahId,
      startVerse: range.start,
      endVerse: range.end,
      setIds: covered.map((s) => s.id).toList(),
      type: type,
      quality: quality,
      notes: notes.trim(),
    );
    _sessions.add(session);

    final previouslyUnlocked = _unlockedAt.keys.toSet();
    _recomputeDerived();
    final newlyUnlocked = <Achievement>[];
    for (final a in _achievements) {
      if (a.isUnlocked && !previouslyUnlocked.contains(a.id)) {
        _unlockedAt[a.id] = a.unlockedAt!;
        newlyUnlocked.add(a);
      }
    }

    final today = MemorizationRules.dateOnly(at);
    final previous = _user.progressOn(today);
    _user = _user.withDailyProgress(DailyProgress(
      date: today,
      tasksDone: _todayPlan.doneTasks,
      tasksTotal: _todayPlan.totalTasks,
      versesCovered: (previous?.versesCovered ?? 0) + session.verseCount,
    ));

    await repository.saveSets(_sets);
    await repository.saveSessions(_sessions);
    await repository.saveUser(_user);
    if (newlyUnlocked.isNotEmpty) await repository.saveAchievements(_unlockedAt);
    notifyListeners();

    return RecordResult(
      session: session,
      updatedSets: updated,
      newlyMemorized: newlyMemorized,
      newlyUnlocked: newlyUnlocked,
      planCompleted: _todayPlan.isComplete,
    );
  }

  // ------------------------------------------------------------ settings

  Future<void> updateSettings(AppSettings Function(AppSettings current) update) async {
    _settings = update(_settings);
    Haptics.enabled = _settings.hapticsEnabled;
    await repository.saveSettings(_settings);
    _recomputeDerived();
    notifyListeners();
  }

  Future<void> setUserName(String name) async {
    _user = _user.copyWith(name: name.trim());
    await repository.saveUser(_user);
    notifyListeners();
  }

  // ------------------------------------------------------- reset / backup

  /// Deletes all progress and settings; keeps the onboarding flag.
  Future<void> resetAll() async {
    await repository.clearAll();
    _apply(AppSnapshot(
      user: User.create(now: now),
      settings: const AppSettings(),
      sets: {},
      sessions: const [],
      achievementsUnlockedAt: {},
    ));
    await repository.saveUser(_user);
    await repository.saveSettings(_settings);
    notifyListeners();
  }

  Map<String, dynamic> exportJson() =>
      AppRepository.toExportJson(snapshot, now: now);

  /// Replaces all data with the content of a backup document.
  Future<void> importJson(Map<String, dynamic> json) async {
    final incoming = AppRepository.fromExportJson(json);
    await repository.clearAll();
    await repository.saveAll(incoming);
    _apply(incoming);
    notifyListeners();
  }
}
