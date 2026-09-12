import 'package:kottab/data/quran_divisions.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/daily_plan.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/services/memorization_rules.dart';

/// Pure planning logic: "Spaced repetition with a rolling review window".
///
/// * **New** (حفظ جديد): the next not-started sets in mushaf order, as many as
///   fit in the day's target — `dailyVerseTarget` ayat, or up to the
///   `rubPerDay`-th rubʿ al-ḥizb marker (see [newVerseTarget]); always at
///   least one when nothing was started today.
/// * **Recent** (مراجعة قريبة): every set inside the rolling window — the most
///   recently started `reviewWindowVerses` ayat — is reviewed every day.
/// * **Old** (مراجعة بعيدة): sets that left the window come due on their SM-2
///   date, whose base interval is `oldReviewCycleDays`.
///
/// A day's plan is fixed at the start of that day: sets first started today
/// are today's *new* material and only join the window from tomorrow, so the
/// order in which the day's tasks are recorded never changes the plan (see
/// [windowSetIdsAt]).
class Scheduler {
  Scheduler._();

  static DateTime dateOnly(DateTime d) => MemorizationRules.dateOnly(d);

  static int _mushafCompare(VerseSet a, VerseSet b) {
    final s = a.surahId.compareTo(b.surahId);
    return s != 0 ? s : a.startVerse.compareTo(b.startVerse);
  }

  /// IDs of the started sets that make up the rolling window: newest first
  /// by [VerseSet.startedAt], accumulated while the total stays below
  /// [windowVerses] (the set that crosses the boundary is included).
  static Set<String> windowSetIds(Iterable<VerseSet> sets, int windowVerses) {
    final started = sets.where((s) => s.isStarted && s.startedAt != null).toList()
      ..sort((a, b) {
        final c = b.startedAt!.compareTo(a.startedAt!);
        return c != 0 ? c : _mushafCompare(b, a);
      });
    final ids = <String>{};
    var cumulative = 0;
    for (final s in started) {
      if (cumulative >= windowVerses) break;
      ids.add(s.id);
      cumulative += s.verseCount;
    }
    return ids;
  }

  /// The window as it stood at the start of [day]: [windowSetIds] over the
  /// sets started *before* that day. A set started on [day] itself is that
  /// day's new material; it pushes older sets out of the window only from the
  /// next day, so recording the new set first cannot drop a review that was
  /// planned for [day], nor turn a *recent* review into an *old* one.
  static Set<String> windowSetIdsAt(
    Iterable<VerseSet> sets,
    int windowVerses,
    DateTime day,
  ) {
    final start = dateOnly(day);
    return windowSetIds(
      sets.where((s) => s.startedAt != null && s.startedAt!.isBefore(start)),
      windowVerses,
    );
  }

  /// Ayat of new material a day brings when its new portion starts at
  /// [from]: the fixed `dailyVerseTarget`, or — with the ḥizb pace — the
  /// distance to the `rubPerDay`-th rubʿ marker, so the portion ends where
  /// the muṣḥaf's marker is.
  static int newVerseTarget(AppSettings settings, VerseSet from) {
    switch (settings.paceUnit) {
      case PaceUnit.ayat:
        return settings.dailyVerseTarget;
      case PaceUnit.rub:
        return QuranDivisions.versesToRubEnd(from.surahId, from.startVerse, settings.rubPerDay);
    }
  }

  /// Next not-started sets in mushaf order that fill [targetVerses] on top
  /// of [alreadyPlannedVerses]. With [reachTarget] the set that crosses the
  /// target is included (a portion that must *reach* a marker); otherwise
  /// only sets that fit are taken. Always returns at least one set when
  /// nothing was planned yet (and one exists).
  static List<VerseSet> nextNewSets(
    List<VerseSet> allSets, {
    required int targetVerses,
    int alreadyPlannedVerses = 0,
    bool reachTarget = false,
  }) {
    final result = <VerseSet>[];
    var planned = alreadyPlannedVerses;
    var any = alreadyPlannedVerses > 0;
    for (final set in allSets) {
      if (set.isStarted) continue;
      final wanted = reachTarget ? planned < targetVerses : planned + set.verseCount <= targetVerses;
      if (wanted || !any) {
        result.add(set);
        planned += set.verseCount;
        any = true;
      } else {
        break;
      }
    }
    return result;
  }

  /// The set the day's new portion is measured from: the first set started
  /// today (mushaf order) when there is one, else the next not-started set.
  static VerseSet? _newPortionStart(List<VerseSet> allSets, List<VerseSet> startedToday) {
    if (startedToday.isNotEmpty) return startedToday.first;
    for (final s in allSets) {
      if (!s.isStarted) return s;
    }
    return null;
  }

  /// The lane a set belongs to on [day] — the same answer the plan of that
  /// day gives, so the session modal and the engine agree with the cards on
  /// screen. A set started on [day] stays in the new lane for the whole day;
  /// a set queued for a prior-knowledge repeat is a recent review.
  static SessionType laneFor(
    VerseSet set,
    Iterable<VerseSet> allSets,
    AppSettings settings,
    DateTime day, {
    List<String> repeatQueue = const [],
  }) {
    if (!set.isStarted || MemorizationRules.isSameDay(set.startedAt, dateOnly(day))) {
      return SessionType.newMemorization;
    }
    if (repeatQueue.contains(set.id) ||
        windowSetIdsAt(allSets, settings.reviewWindowVerses, day).contains(set.id)) {
      return SessionType.recentReview;
    }
    return SessionType.oldReview;
  }

  /// The part of the repeat queue that belongs to [day]: whatever was
  /// already reviewed today, then pending sets until the review-window size
  /// is reached (at least one).
  static List<VerseSet> repeatChunk(
    List<String> repeatQueue,
    Map<String, VerseSet> byId,
    AppSettings settings,
    DateTime day,
  ) {
    final chunk = <VerseSet>[];
    var verses = 0;
    for (final id in repeatQueue) {
      final s = byId[id];
      if (s == null) continue;
      final doneToday = MemorizationRules.isSameDay(s.lastReviewAt, dateOnly(day));
      if (!doneToday && chunk.isNotEmpty && verses >= settings.reviewWindowVerses) break;
      chunk.add(s);
      verses += s.verseCount;
    }
    return chunk;
  }

  /// Builds the plan for [day] from the current state of [allSets]
  /// (mushaf order, with state applied). While [repeatQueue] holds sets
  /// (a prior-knowledge repeat in progress) the new lane pauses and the
  /// day's chunk of the queue joins the recent lane.
  static DailyPlan buildPlan({
    required DateTime day,
    required List<VerseSet> allSets,
    required AppSettings settings,
    List<String> repeatQueue = const [],
  }) {
    final today = dateOnly(day);
    bool isToday(DateTime? d) => MemorizationRules.isSameDay(d, today);
    final byId = {for (final s in allSets) s.id: s};
    final repeating = repeatChunk(repeatQueue, byId, settings, today);
    final repeatingIds = {for (final s in repeating) s.id};

    // New lane.
    final startedToday = allSets.where((s) => isToday(s.startedAt)).toList()
      ..sort(_mushafCompare);
    final startedTodayVerses =
        startedToday.fold<int>(0, (sum, s) => sum + s.verseCount);
    final portionStart = _newPortionStart(allSets, startedToday);
    final newTasks = <PlannedTask>[
      for (final s in startedToday)
        PlannedTask(set: s, lane: SessionType.newMemorization, done: true),
      if (portionStart != null && repeating.isEmpty)
        for (final s in nextNewSets(
          allSets,
          targetVerses: newVerseTarget(settings, portionStart),
          alreadyPlannedVerses: startedTodayVerses,
          reachTarget: settings.paceUnit == PaceUnit.rub,
        ))
          PlannedTask(set: s, lane: SessionType.newMemorization, done: false),
    ];

    // Recent lane: the window as it stood this morning (sets started today
    // are in the new lane above and join the window tomorrow).
    final window = windowSetIdsAt(allSets, settings.reviewWindowVerses, today);
    final recentTasks = <PlannedTask>[
      for (final s in allSets)
        if (window.contains(s.id) || repeatingIds.contains(s.id))
          PlannedTask(
            set: s,
            lane: SessionType.recentReview,
            done: isToday(s.lastReviewAt),
          ),
    ];

    // Old lane.
    final pending = <PlannedTask>[];
    final finished = <PlannedTask>[];
    for (final s in allSets) {
      if (!s.isStarted ||
          window.contains(s.id) ||
          repeatQueue.contains(s.id) ||
          isToday(s.startedAt)) {
        continue;
      }
      if (isToday(s.lastReviewAt)) {
        finished.add(PlannedTask(
          set: s,
          lane: SessionType.oldReview,
          done: true,
          dueDate: today,
        ));
        continue;
      }
      final due = MemorizationRules.dueDate(s, settings.oldReviewCycleDays);
      if (!due.isAfter(today)) {
        pending.add(PlannedTask(
          set: s,
          lane: SessionType.oldReview,
          done: false,
          dueDate: due,
        ));
      }
    }
    pending.sort((a, b) {
      final c = a.dueDate!.compareTo(b.dueDate!);
      return c != 0 ? c : _mushafCompare(a.set, b.set);
    });

    return DailyPlan(
      date: today,
      newTasks: newTasks,
      recentTasks: recentTasks,
      oldTasks: [...pending, ...finished],
    );
  }

  /// Today's plan followed by a projection of the next [days - 1] days that
  /// assumes every planned task is completed with a good quality.
  static List<DailyPlan> buildWeek({
    required DateTime today,
    required List<VerseSet> allSets,
    required AppSettings settings,
    List<String> repeatQueue = const [],
    int days = 7,
  }) {
    final plans = <DailyPlan>[];
    var simulated = List<VerseSet>.from(allSets);
    var queue = List<String>.from(repeatQueue);
    var day = dateOnly(today);

    for (var i = 0; i < days; i++) {
      final plan = buildPlan(day: day, allSets: simulated, settings: settings, repeatQueue: queue);
      plans.add(plan);

      // Assume the remaining tasks of this day get done, then move on.
      final byId = {for (final s in simulated) s.id: s};
      for (final task in plan.allTasks) {
        if (task.done) continue;
        byId[task.set.id] = MemorizationRules.applySession(
          byId[task.set.id]!,
          at: day.add(const Duration(hours: 12)),
          quality: MemorizationRules.goodQuality + 0.1,
          asOldReview: task.lane == SessionType.oldReview,
          oldReviewCycleDays: settings.oldReviewCycleDays,
        );
      }
      simulated = [for (final s in simulated) byId[s.id]!];
      // Repeated sets leave the queue once their day is over.
      final reviewedToday = {
        for (final s in simulated)
          if (MemorizationRules.isSameDay(s.lastReviewAt, day)) s.id,
      };
      queue = [for (final id in queue) if (!reviewedToday.contains(id)) id];
      day = MemorizationRules.addDays(day, 1);
    }
    return plans;
  }
}
