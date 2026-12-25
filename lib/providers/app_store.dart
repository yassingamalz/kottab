import 'dart:math' show max;
import 'package:flutter/foundation.dart';
import 'package:kottab/data/app_repository.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/data/quran_divisions.dart';
import 'package:kottab/models/achievement.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/daily_plan.dart';
import 'package:kottab/models/memorization_order.dart';
import 'package:kottab/models/memorization_session.dart';
import 'package:kottab/models/mistake.dart';
import 'package:kottab/models/prior_knowledge.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/statistics_model.dart';
import 'package:kottab/models/surah_model.dart';
import 'package:kottab/models/user_model.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/services/achievement_service.dart';
import 'package:kottab/services/forecast_service.dart';
import 'package:kottab/services/memorization_rules.dart';
import 'package:kottab/services/milestones.dart';
import 'package:kottab/services/prior_knowledge_service.dart';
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

  /// The greatest thing this session completed, if any.
  final Milestone? milestone;

  const RecordResult({
    required this.session,
    required this.updatedSets,
    required this.newlyMemorized,
    required this.newlyUnlocked,
    required this.planCompleted,
    this.milestone,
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

  /// Set when the stored data could not be read. The store then holds no
  /// data, and the app shows `LoadErrorScreen` instead of its screens, so
  /// nothing can be saved over what is there.
  Object? get loadError => _loadError;

  bool _onboardingDone = false;
  bool get onboardingDone => _onboardingDone;

  /// Copies of damaged documents that are kept on the device.
  Map<String, List<String>> _unreadable = const {};
  Map<String, List<String>> get unreadableCopies => _unreadable;

  User _user = User.create();
  AppSettings _settings = const AppSettings();
  Map<String, VerseSet> _sets = {};
  List<MemorizationSession> _sessions = [];
  Map<String, DateTime> _unlockedAt = {};
  PriorKnowledge _prior = PriorKnowledge.none;
  List<Mistake> _mistakes = const [];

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
  PriorKnowledge get priorKnowledge => _prior;
  List<Mistake> get mistakes => _mistakes;
  List<MemorizationSession> get sessions => List.unmodifiable(_sessions);

  /// Every verse set of the Quran in mushaf order, with state applied.
  List<VerseSet> get allSets => _allSets;
  List<Surah> get surahs => _surahs;
  DailyPlan get todayPlan => _todayPlan;
  List<DailyPlan> get weekPlan => _weekPlan;
  Statistics get statistics => _stats;
  List<Achievement> get achievements => _achievements;

  /// Goes up when everything was replaced (reset, import), for what keeps
  /// its own copy of a document.
  int get replacedCount => _replacedCount;
  int _replacedCount = 0;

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
  SessionType laneFor(VerseSet set) =>
      Scheduler.laneFor(set, _allSets, _settings, now, repeatQueue: _prior.repeatQueue, repeatFrom: _prior.repeatQueuedAt);

  // ---------------------------------------------------------------- load

  /// [acceptUnreadable]: go on with what is readable (the user's decision on
  /// the error screen); a copy of the damaged documents is kept.
  Future<void> load({bool acceptUnreadable = false}) async {
    if (_isLoading) return;
    _isLoading = true;
    notifyListeners();
    try {
      // First: an import from the error screen must not lead to onboarding.
      _onboardingDone = await repository.isOnboardingDone();
      final snapshot = await repository.load(now: now, acceptUnreadable: acceptUnreadable);
      _apply(snapshot);
      await _startDay(now);
      _isLoaded = true;
      _loadError = null;
    } catch (e, st) {
      AppLogger.e('Failed to load app data', error: e, stackTrace: st);
      _loadError = e;
      _isLoaded = false;
      _apply(AppSnapshot(
        user: User.create(now: now),
        settings: const AppSettings(),
        sets: {},
        sessions: const [],
        achievementsUnlockedAt: {},
      ));
    } finally {
      await _refreshUnreadable();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _refreshUnreadable() async {
    try {
      _unreadable = await repository.unreadableCopies();
    } catch (e) {
      AppLogger.e('Unreadable copies not available', error: e);
    }
  }

  void _apply(AppSnapshot s) {
    _user = s.user;
    _settings = s.settings;
    Haptics.enabled = _settings.hapticsEnabled;
    _sets = Map.of(s.sets);
    _sessions = List.of(s.sessions);
    _unlockedAt = Map.of(s.achievementsUnlockedAt);
    _prior = s.priorKnowledge;
    _mistakes = List.unmodifiable(s.mistakes);
    _recomputeDerived();
  }

  AppSnapshot get snapshot => AppSnapshot(
        user: _user,
        settings: _settings,
        sets: Map.unmodifiable(_sets),
        sessions: List.unmodifiable(_sessions),
        achievementsUnlockedAt: Map.unmodifiable(_unlockedAt),
        priorKnowledge: _prior,
        mistakes: _mistakes,
      );

  /// Days of history the UI shows (weekly rings, 14-day list).
  static const int historyDays = 14;

  /// Recomputes the plan when the calendar day has changed (call on resume)
  /// and writes the days that went by without a session into the history.
  Future<void> refreshIfDayChanged() async {
    if (!_isLoaded) return;
    if (MemorizationRules.isSameDay(_derivedFor, now)) return;
    await _startDay(now);
    notifyListeners();
  }

  /// Day-change bookkeeping: closes the days that went by, drops repeated
  /// sets from the repeat queue, and recomputes today's plan.
  Future<void> _startDay(DateTime today) async {
    _recomputeDerived();
    await _keepUnlocks();
    if (_recordMissedDays(today)) await repository.saveUser(_user);
    if (_pruneRepeatQueue(today)) {
      await repository.savePriorKnowledge(_prior);
      _recomputeDerived();
    }
  }

  /// For a change that may come after midnight with the app still open: the
  /// days that went by are closed with the settings they had.
  Future<void> _closePastDays() async {
    if (_isLoaded && !MemorizationRules.isSameDay(_derivedFor, now)) await _startDay(now);
  }

  /// Unlocked outside a session (by prior knowledge): the date is kept now,
  /// the next session announces them.
  final Set<String> _toAnnounce = {};

  Future<void> _keepUnlocks() async {
    final added = _achievements.where((a) => a.isUnlocked && !_unlockedAt.containsKey(a.id)).toList();
    if (added.isEmpty) return;
    for (final a in added) {
      _unlockedAt[a.id] = a.unlockedAt!;
      _toAnnounce.add(a.id);
    }
    await repository.saveAchievements(_unlockedAt);
  }

  /// Today's entry in the history follows a plan that changed without a
  /// session. A day with nothing recorded has no entry yet.
  Future<void> _syncToday() async {
    final entry = _user.progressOn(MemorizationRules.dateOnly(now));
    if (entry == null) return;
    if (entry.tasksDone == _todayPlan.doneTasks && entry.tasksTotal == _todayPlan.totalTasks) return;
    _user = _user.withDailyProgress(DailyProgress(
      date: entry.date,
      tasksDone: _todayPlan.doneTasks,
      tasksTotal: _todayPlan.totalTasks,
      versesCovered: entry.versesCovered,
    ));
    await repository.saveUser(_user);
  }

  /// Removes from the repeat queue every set reviewed on an earlier day
  /// since it was queued (today's are kept so they show as done).
  bool _pruneRepeatQueue(DateTime today) {
    if (!_prior.isRepeating) return false;
    final kept = [
      for (final id in _prior.repeatQueue)
        if (!_prior.repeatDone(_sets[id]?.lastReviewAt, today)) id,
    ];
    if (kept.length == _prior.repeatQueue.length) return false;
    _prior = _prior.copyWith(repeatQueue: kept, clearRepeatQueuedAt: kept.isEmpty);
    return true;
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
        final plan = planIfUntouched(day);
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

  /// The plan [day] has when nothing is recorded between now and then.
  DailyPlan planIfUntouched(DateTime day) => Scheduler.buildPlan(
        day: day,
        allSets: _allSets,
        settings: _settings,
        repeatQueue: [
          for (final id in _prior.repeatQueue)
            if (!_prior.repeatDone(_sets[id]?.lastReviewAt, day)) id,
        ],
        repeatFrom: _prior.repeatQueuedAt,
        firstPassDailyVerses: _prior.firstPassDailyVerses,
      );

  void _recomputeDerived() {
    _forecast = null;
    _pastPace = null;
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
    _todayPlan = Scheduler.buildPlan(
      day: today,
      allSets: _allSets,
      settings: _settings,
      repeatQueue: _prior.repeatQueue,
      repeatFrom: _prior.repeatQueuedAt,
      firstPassDailyVerses: _prior.firstPassDailyVerses,
    );
    _weekPlan = Scheduler.buildWeek(
      today: today,
      allSets: _allSets,
      settings: _settings,
      repeatQueue: _prior.repeatQueue,
      repeatFrom: _prior.repeatQueuedAt,
      firstPassDailyVerses: _prior.firstPassDailyVerses,
    );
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
      // before this session is applied.
      await _startDay(at);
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
      // The engine follows where the set stands in today's plan, whatever
      // label the user picked and whatever was recorded earlier today.
      final next = MemorizationRules.applySession(
        current,
        at: at,
        quality: quality,
        asOldReview: Scheduler.advancesSpacing(current, _allSets, _settings, at),
        oldReviewCycleDays: _settings.oldReviewCycleDays,
      );
      _sets[fresh.id] = next;
      updated.add(next);
      if (!current.isMemorized && next.isMemorized) newlyMemorized.add(next);
    }

    final completedSurah = _surahToAnnounce({for (final s in updated) if (s.startedAt == at) s.id}, at);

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
    if (completedSurah != null) _settings = _settings.copyWith(stationSurah: completedSurah);
    _recomputeDerived();
    final newlyUnlocked = <Achievement>[];
    for (final a in _achievements) {
      if (a.isUnlocked && !previouslyUnlocked.contains(a.id)) {
        _unlockedAt[a.id] = a.unlockedAt!;
        newlyUnlocked.add(a);
      } else if (_toAnnounce.contains(a.id)) {
        newlyUnlocked.add(a);
      }
    }
    _toAnnounce.clear();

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
    if (completedSurah != null) await repository.saveSettings(_settings);
    notifyListeners();

    return RecordResult(
      session: session,
      updatedSets: updated,
      newlyMemorized: newlyMemorized,
      newlyUnlocked: newlyUnlocked,
      planCompleted: _todayPlan.isComplete,
      milestone: Milestone.reached(
        _allSets,
        {for (final s in updated) if (s.startedAt == at) s.id},
      ).firstOrNull,
    );
  }

  // --------------------------------------------- the station after a surah

  /// The surah to announce when the sets [fresh] have just been started: one
  /// they completed. A surah inside one quarter only counts at the end of the
  /// part the user chose (or of the Quran); short surahs come one after the
  /// other and asking every time would tire.
  int? _surahToAnnounce(Set<String> fresh, DateTime at) {
    if (fresh.isEmpty || !_settings.askAfterSurah || _settings.newPaused) return null;
    if (MemorizationRules.isSameDay(_settings.stationShownOn, at)) return null;
    bool done(int surah) => QuranData.setsForSurah(surah).every((s) => _sets[s.id]?.isStarted ?? false);
    final chosen = _settings.newOrder.on(at).chosenSurahs;
    for (final id in {for (final s in fresh) QuranData.findSet(s)!.surahId}) {
      if (!done(id)) continue;
      if (!_isShort(id) || (chosen.contains(id) && chosen.every(done)) || nextNewSetLeft == null) return id;
    }
    return null;
  }

  static bool _isShort(int surah) =>
      QuranDivisions.rubOf(surah, 1) == QuranDivisions.rubOf(surah, QuranData.getSurahById(surah).verseCount);

  /// The first set not started, read from the stored state.
  VerseSet? get nextNewSetLeft =>
      QuranData.allSets().where((s) => !(_sets[s.id]?.isStarted ?? false)).firstOrNull;

  /// A surah just finished, whose station waits to be shown.
  int? get pendingStation => _settings.stationSurah;

  /// What the station is about: the chosen part when it ends with this
  /// surah, else the surah.
  Milestone stationMilestone(int surah) {
    if (nextNewSet() == null) return const Milestone(MilestoneKind.quran, 0);
    final amma = _surahs.skip(77).every((s) => s.verseSets.every((v) => v.isStarted));
    return surah >= 78 && amma && _isShort(surah)
        ? const Milestone(MilestoneKind.juz, 30)
        : Milestone(MilestoneKind.surah, surah);
  }

  /// The station was shown. Whatever the user did with it, the plan goes on
  /// as it is unless they chose otherwise.
  Future<void> closeStation() async {
    if (_settings.stationSurah == null) return;
    await updateSettings((s) => s.copyWith(clearStation: true, stationShownOn: now));
  }

  /// Stops new material until [resumeNew]. The usual reviews go on; the
  /// surahs in [repeat] are also repeated whole, one review group a day (from
  /// tomorrow when something is recorded today).
  Future<void> pauseNew({List<int> repeat = const []}) async {
    await _closePastDays();
    final at = now;
    final recordedToday = _sessions.any((s) => MemorizationRules.isSameDay(s.date, at));
    final running = [
      for (final id in _prior.repeatQueue)
        if (!_prior.repeatDone(_sets[id]?.lastReviewAt, MemorizationRules.addDays(at, 1))) id,
    ];
    final queue = {
      ...running,
      for (final surah in repeat)
        for (final s in _surahs[surah - 1].verseSets)
          if (s.isStarted) s.id,
    }.toList();
    final from = recordedToday ? MemorizationRules.addDays(at, 1) : at;
    _prior = _prior.copyWith(
      repeatQueue: queue,
      repeatQueuedAt: queue.isEmpty ? null : (repeat.isEmpty ? _prior.repeatQueuedAt : from),
      clearRepeatQueuedAt: queue.isEmpty,
    );
    await repository.savePriorKnowledge(_prior);
    await updateSettings((s) => s.copyWith(newPaused: true));
  }

  /// New material goes on; what is left of a repeat returns on its usual
  /// dates.
  Future<void> resumeNew() async {
    await _closePastDays();
    _prior = _prior.copyWith(repeatQueue: const [], clearRepeatQueuedAt: true);
    await repository.savePriorKnowledge(_prior);
    await updateSettings((s) => s.copyWith(newPaused: false));
  }

  /// What is left of the running repeat, today's part aside once it is done.
  ({List<int> surahs, int verses, int days}) get repeatLeft {
    final left = [
      for (final id in _prior.repeatQueue)
        if (!_prior.repeatDone(_sets[id]?.lastReviewAt, MemorizationRules.addDays(now, 1))) id,
    ];
    final queued = _prior.repeatQueuedAt;
    final begins = queued != null && queued.isAfter(now) ? queued : now;
    return (
      surahs: {for (final id in left) _sets[id]!.surahId}.toList(),
      verses: left.fold(0, (sum, id) => sum + _sets[id]!.verseCount),
      days: ForecastService.repeatDays(from: begins, allSets: _allSets, settings: _settings, repeatQueue: left),
    );
  }

  // ----------------------------------------------------- prior knowledge

  static Map<int, int> _snapped(Map<int, int> knownUpTo) => {
        for (final e in knownUpTo.entries)
          if (QuranData.isValidSurahId(e.key) && PriorKnowledgeService.snapDown(e.key, e.value) > 0)
            e.key: PriorKnowledgeService.snapDown(e.key, e.value),
      };

  /// The first review of everything in [knownUpTo] (what was already reviewed
  /// in the app aside): how many days it takes and how many ayat a day. With
  /// [days] null, at the usual pace of one review group a day.
  ({int days, int dailyVerses}) firstPass(Map<int, int> knownUpTo, {int? days}) {
    final result = PriorKnowledgeService.apply(
      allSets: _allSets,
      knownUpTo: _snapped(knownUpTo),
      settings: _settings,
      now: now,
      firstPassDays: days,
      respread: true,
      previousKnownUpTo: _prior.knownUpTo,
    );
    return (days: result.firstPassDays, dailyVerses: result.firstPassDailyVerses);
  }

  /// What a daily target of [targetVerses] really brings from here on.
  int realDailyVerses(int targetVerses) =>
      Scheduler.realDailyVerses(_settings.newOrder.apply(_allSets), targetVerses);

  // ------------------------------------------------------------- forecast
  //
  // Worked out when a screen asks for it, and kept until something changes.

  (Forecast?,)? _forecast;
  (PastPace?,)? _pastPace;

  /// How the plan would go on; null when it brings no new material.
  Forecast? get forecast => (_forecast ??= (forecastWith(_settings),)).$1;

  /// The same with other [settings], before they are chosen.
  Forecast? forecastWith(AppSettings settings) => ForecastService.byPlan(
        today: now,
        allSets: _allSets,
        settings: settings,
        repeatQueue: _prior.repeatQueue,
        repeatFrom: _prior.repeatQueuedAt,
      );

  /// The user's own pace; null while there is too little to go by.
  PastPace? get pastPace => (_pastPace ??=
          (ForecastService.pastPace(now: now, sessions: _sessions, allSets: _allSets),))
      .$1;

  /// What the user is working towards.
  ForecastGoal? get currentGoal => ForecastGoal.current(_settings.newOrder, _allSets);

  /// What was completed today, the greatest first.
  List<Milestone> get milestonesToday => Milestone.reached(
        _allSets,
        {for (final s in _allSets) if (MemorizationRules.isSameDay(s.startedAt, now)) s.id},
      );

  /// The user is back after [awayDays] days or more without a session.
  static const int awayDays = 3;
  bool get isBackAfterBreak =>
      _sessions.isNotEmpty && MemorizationRules.daysBetween(_sessions.last.date, now) >= awayDays;

  // ------------------------------------------------ order of memorization

  /// The next set [order] takes, whatever today's plan is; null when
  /// everything is started.
  VerseSet? nextNewSet([MemorizationOrder? order]) =>
      (order ?? _settings.newOrder).apply(_allSets).where((s) => !s.isStarted).firstOrNull;

  /// Where new material goes on after the surahs chosen in [order].
  VerseSet? nextAfterChosen(MemorizationOrder order) {
    final chosen = order.chosenSurahs.toSet();
    return _allSets.where((s) => !s.isStarted && !chosen.contains(s.surahId)).firstOrNull;
  }

  /// The surah new material is in the middle of, if any.
  int? get surahInProgress {
    final next = nextNewSet(_settings.newOrder.on(now));
    if (next == null) return null;
    final begun = _surahs[next.surahId - 1].verseSets.any((s) => s.isStarted && !s.priorKnowledge);
    return begun ? next.surahId : null;
  }

  /// The surah the user would leave unfinished by changing to [order]: the
  /// screen asks whether to finish it first.
  int? surahLeftBy(MemorizationOrder order) {
    final surah = surahInProgress;
    return surah == null || nextNewSet(order)?.surahId == surah ? null : surah;
  }

  bool get _newRecordedToday => _allSets.any((s) => MemorizationRules.isSameDay(s.startedAt, now));

  /// The day a new order would begin: tomorrow once new material of today is
  /// recorded, since the plan of a day in progress does not change.
  DateTime get orderStartDay =>
      _newRecordedToday ? MemorizationRules.addDays(now, 1) : MemorizationRules.dateOnly(now);

  /// Today's order, without the schedule it came with.
  MemorizationOrder get _runningOrder {
    final today = _settings.newOrder.on(now);
    return today.scheduled(finishFirst: today.finishFirst);
  }

  /// [order] as it would be stored now.
  MemorizationOrder scheduleOrder(MemorizationOrder order, {int? finishFirst}) {
    final running = _runningOrder;
    if (order.sameChoice(running) && finishFirst == running.finishFirst) return running;
    return order.scheduled(
      finishFirst: finishFirst,
      startsOn: _newRecordedToday ? orderStartDay : null,
      previous: running,
    );
  }

  /// Changes only what comes next in the new lane: nothing memorized, no
  /// review and no session is touched.
  Future<void> setNewOrder(MemorizationOrder order, {int? finishFirst}) async {
    await _closePastDays();
    await updateSettings((s) => s.copyWith(newOrder: scheduleOrder(order, finishFirst: finishFirst)));
  }

  /// Applies the wizard's answers (surah id → last known ayah): known sets
  /// become memorized prior knowledge, un-marked ones go back to what they
  /// were before, the known tail before the starting point seeds the rolling
  /// window and the rest is spread over the old lane. Safe to call again
  /// with corrected answers. [firstPassDays]: how long the first review of
  /// that rest takes (null = one review group a day).
  Future<void> applyPriorKnowledge(Map<int, int> knownUpTo, {int? firstPassDays}) async {
    await _closePastDays();
    final at = now;
    final answers = _snapped(knownUpTo);
    final respread = firstPassDays != _prior.firstPassDays;
    final result = PriorKnowledgeService.apply(
      allSets: _allSets,
      knownUpTo: answers,
      settings: _settings,
      now: at,
      firstPassDays: firstPassDays,
      respread: respread,
      previousKnownUpTo: _prior.knownUpTo,
      decidedSurahs: PriorKnowledgeService.decidedSurahs(
        decisions: _prior.reachDecisions,
        previousKnownUpTo: _prior.knownUpTo,
        knownUpTo: answers,
      ),
    );
    _sets = {for (final s in result.sets) if (s.isStarted) s.id: s};
    final decisions = PriorKnowledgeService.reconcileDecisions(
      previous: _prior.reachDecisions,
      previousKnownUpTo: _prior.knownUpTo,
      knownUpTo: answers,
      startingSurahId: result.startingSet?.surahId,
    );
    // A repeat that is running goes on, unless its surah was changed.
    final queue = [
      for (final id in _prior.repeatQueue)
        if (_sets[id] != null && answers[_sets[id]!.surahId] == _prior.knownUpTo[_sets[id]!.surahId]) id,
    ];
    _prior = PriorKnowledge(
      knownUpTo: answers,
      updatedAt: at,
      reachDecisions: decisions,
      repeatQueue: queue,
      repeatQueuedAt: queue.isEmpty ? null : _prior.repeatQueuedAt,
      firstPassDays: firstPassDays,
      // An edit that schedules only a few more sets keeps the pace it had.
      firstPassDailyVerses: respread
          ? result.firstPassDailyVerses
          : max(result.firstPassDailyVerses, _prior.firstPassDailyVerses),
    );
    _recomputeDerived();
    await repository.saveSets(_sets);
    await repository.savePriorKnowledge(_prior);
    await _keepUnlocks();
    await _syncToday();
    notifyListeners();
  }

  /// The surah to ask «هل تراجع ما تحفظه منها أولًا؟» about: the new lane
  /// is about to start a surah with prior-known sets that has not been
  /// decided yet. Null when there is nothing to ask.
  int? get pendingReachPrompt {
    if (_prior.isEmpty || _prior.isRepeating) return null;
    for (final task in _todayPlan.newTasks) {
      if (task.done) continue;
      final surah = task.surahId;
      if (!_prior.knownUpTo.containsKey(surah)) return null;
      if (_prior.reachDecisions.containsKey(surah)) return null;
      if (!_allSets.any((s) => s.surahId == surah && s.priorKnowledge)) return null;
      return surah;
    }
    return null;
  }

  /// Answers the reach prompt for [surahId]. With [repeatFirst] the known
  /// sets of the surah are queued as recent reviews at the review-window
  /// pace and new material pauses until the queue is done.
  Future<void> answerReachPrompt(int surahId, {required bool repeatFirst}) async {
    await _closePastDays();
    final decisions = Map<int, ReachDecision>.from(_prior.reachDecisions)
      ..[surahId] = repeatFirst ? ReachDecision.repeatFirst : ReachDecision.continueNew;
    final queue = repeatFirst ? PriorKnowledgeService.repeatQueueFor(surahId, _allSets) : const <String>[];
    _prior = _prior.copyWith(
      reachDecisions: decisions,
      repeatQueue: queue,
      repeatQueuedAt: queue.isEmpty ? null : now,
      clearRepeatQueuedAt: queue.isEmpty,
    );
    _recomputeDerived();
    await repository.savePriorKnowledge(_prior);
    await _syncToday();
    notifyListeners();
  }

  // ------------------------------------------------- recitation mistakes
  //
  // They are kept the moment they are marked, one entry a day, with or
  // without a recorded session, and change neither quality nor plan.

  /// The mistakes that touch these ayat, in muṣḥaf order.
  List<Mistake> mistakesIn(int surahId, int startVerse, int endVerse) => [
        for (final m in _mistakes)
          if (m.spot.surahId == surahId && m.spot.ayah <= endVerse && m.spot.lastAyah >= startVerse) m,
      ]..sort((a, b) {
          final (x, y) = (a.spot, b.spot);
          for (final d in [x.ayah - y.ayah, (x.word ?? 0) - (y.word ?? 0), (x.letter ?? 0) - (y.letter ?? 0)]) {
            if (d != 0) return d;
          }
          return 0;
        });

  /// Those not corrected yet.
  int openMistakesIn(int surahId, int startVerse, int endVerse) =>
      mistakesIn(surahId, startVerse, endVerse).where((m) => m.isOpen).length;

  /// Marks that [kind] happened at [spot] today, or takes today's mark back.
  Future<void> markMistake(MistakeSpot spot, MistakeKind kind, {bool happened = true, String? note}) async {
    final i = _mistakes.indexWhere((m) => m.isAt(spot, kind));
    if (i < 0) {
      if (!happened) return;
      final today = MemorizationRules.dateOnly(now);
      final added = Mistake(spot: spot, code: kind.name, note: note ?? '', history: {today: true});
      return _saveMistakes([..._mistakes, added]);
    }
    final marked = _mistakes[i].withEntry(now, happened ? true : null);
    await _replaceMistake(_mistakes[i], marked?.copyWith(note: note));
  }

  /// The answer for an earlier mistake today: true again, false correct,
  /// null not answered.
  Future<void> answerMistake(Mistake mistake, bool? again) =>
      _replaceMistake(mistake, mistake.withEntry(now, again));

  Future<void> answerMistakesCorrect(Iterable<Mistake> mistakes) {
    final answered = mistakes.toSet();
    return _saveMistakes([for (final m in _mistakes) answered.contains(m) ? m.withEntry(now, false)! : m]);
  }

  Future<void> deleteMistake(Mistake mistake) => _replaceMistake(mistake, null);

  Future<void> _replaceMistake(Mistake old, Mistake? next) => _saveMistakes([
        for (final m in _mistakes)
          if (m.spot != old.spot || m.code != old.code) m else if (next != null) next,
      ]);

  Future<void> _saveMistakes(List<Mistake> next) async {
    _mistakes = List.unmodifiable(next);
    notifyListeners();
    await repository.saveMistakes(_mistakes);
  }

  // ------------------------------------------------------------ settings

  Future<void> updateSettings(AppSettings Function(AppSettings current) update) async {
    await _closePastDays();
    _settings = update(_settings);
    Haptics.enabled = _settings.hapticsEnabled;
    await repository.saveSettings(_settings);
    _recomputeDerived();
    await _syncToday();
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
    _toAnnounce.clear();
    _replacedCount++;
    _apply(AppSnapshot(
      user: User.create(now: now),
      settings: const AppSettings(),
      sets: {},
      sessions: const [],
      achievementsUnlockedAt: {},
    ));
    await repository.saveUser(_user);
    await repository.saveSettings(_settings);
    await _refreshUnreadable();
    notifyListeners();
  }

  Map<String, dynamic> exportJson() =>
      AppRepository.toExportJson(snapshot, now: now);

  /// Replaces all data with the content of a backup document. On an error
  /// the current data stays.
  Future<void> importJson(Map<String, dynamic> json) async {
    final incoming = AppRepository.fromExportJson(json);
    await repository.replaceAll(incoming, previous: _isLoaded ? snapshot : null, now: now);
    _toAnnounce.clear();
    _apply(incoming);
    await _startDay(now);
    _replacedCount++;
    _isLoaded = true;
    _loadError = null;
    await _refreshUnreadable();
    notifyListeners();
  }
}
