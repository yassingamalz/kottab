import 'package:kottab/data/quran_divisions.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/daily_plan.dart';
import 'package:kottab/models/memorization_order.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/services/memorization_rules.dart';

/// Pure planning logic: "Spaced repetition with a rolling review window".
///
/// * **New** (حفظ جديد): on a memorization day, the next not-started sets in
///   the order the user chose (`newOrder`, mushaf order by default) that make up the day's portion — the run closest to
///   `dailyVerseTarget` ayat, or exactly up to the `rubPerDay`-th rubʿ
///   al-ḥizb marker (see [newVerseTarget]); always at least one set when
///   nothing was started today.
/// * **Recent** (مراجعة قريبة): every set inside the rolling window — the
///   most recently started `reviewWindowVerses` ayat, or the most recently
///   started `reviewWindowRubs` quarters — is reviewed every day.
/// * **Old** (مراجعة بعيدة): sets that left the window come due on their SM-2
///   date, whose base interval is `oldReviewCycleDays`.
///
/// The plan's unit is a [PlannedTask]: a continuous range of one surah made
/// of contiguous sets in the same state (see [group]). Sets remain the unit
/// of state; a task is recorded as one session over its whole range.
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

  static int _rubOf(VerseSet s) => QuranDivisions.rubOf(s.surahId, s.startVerse);

  /// IDs of the started sets that make up the rolling window, taken newest
  /// first by [VerseSet.startedAt]: with the ayat pace, accumulated while
  /// the total stays below `reviewWindowVerses` (the set that crosses the
  /// boundary is included); with the ḥizb pace, every started set of the
  /// `reviewWindowRubs` most recently started quarters.
  static Set<String> windowSetIds(Iterable<VerseSet> sets, AppSettings settings) {
    final started = sets.where((s) => s.isStarted && s.startedAt != null).toList()
      ..sort((a, b) {
        final c = b.startedAt!.compareTo(a.startedAt!);
        return c != 0 ? c : _mushafCompare(b, a);
      });
    switch (settings.paceUnit) {
      case PaceUnit.ayat:
        final ids = <String>{};
        var cumulative = 0;
        for (final s in started) {
          if (cumulative >= settings.reviewWindowVerses) break;
          ids.add(s.id);
          cumulative += s.verseCount;
        }
        return ids;
      case PaceUnit.rub:
        final rubs = <int>{};
        for (final s in started) {
          if (rubs.length < settings.reviewWindowRubs) rubs.add(_rubOf(s));
        }
        return {for (final s in started) if (rubs.contains(_rubOf(s))) s.id};
    }
  }

  /// The window as it stood at the start of [day]: [windowSetIds] over the
  /// sets started *before* that day. A set started on [day] itself is that
  /// day's new material; it pushes older sets out of the window only from the
  /// next day, so recording the new set first cannot drop a review that was
  /// planned for [day], nor turn a *recent* review into an *old* one.
  static Set<String> windowSetIdsAt(
    Iterable<VerseSet> sets,
    AppSettings settings,
    DateTime day,
  ) {
    final start = dateOnly(day);
    return windowSetIds(
      sets.where((s) => s.startedAt != null && s.startedAt!.isBefore(start)),
      settings,
    );
  }

  /// Ayat of new material a day brings when its new portion starts at
  /// [from]: the fixed `dailyVerseTarget`, or — with the ḥizb pace — the
  /// distance to the `rubPerDay`-th rubʿ marker, so the portion ends where
  /// the muṣḥaf's marker is (every rubʿ is made of whole sets).
  static int newVerseTarget(AppSettings settings, VerseSet from) {
    switch (settings.paceUnit) {
      case PaceUnit.ayat:
        return settings.dailyVerseTarget;
      case PaceUnit.rub:
        return QuranDivisions.versesToRubEnd(from.surahId, from.startVerse, settings.rubPerDay);
    }
  }

  /// Next not-started sets of [allSets], in the order given, that fill [targetVerses] on top
  /// of [alreadyPlannedVerses]: the run whose total is closest to the
  /// target (ties → fewer sets). Always returns at least one set when
  /// nothing was planned yet (and one exists).
  static List<VerseSet> nextNewSets(
    List<VerseSet> allSets, {
    required int targetVerses,
    int alreadyPlannedVerses = 0,
  }) {
    final candidates = <VerseSet>[];
    var planned = alreadyPlannedVerses;
    var take = 0;
    var bestDistance = (planned - targetVerses).abs();
    for (final set in allSets) {
      if (set.isStarted) continue;
      final first = alreadyPlannedVerses == 0 && candidates.isEmpty;
      candidates.add(set);
      planned += set.verseCount;
      final distance = (planned - targetVerses).abs();
      if (first || distance < bestDistance) {
        take = candidates.length;
        bestDistance = distance;
      }
      if (planned >= targetVerses) break;
    }
    return candidates.sublist(0, take);
  }

  /// What a day of new material really brings with the ayat pace, on average
  /// over the next [days] portions: sets are never split, so a small target
  /// cannot be met exactly.
  static int realDailyVerses(List<VerseSet> allSets, int targetVerses, {int days = 10}) {
    var rest = [for (final s in allSets) if (!s.isStarted) s];
    var verses = 0;
    var portions = 0;
    while (portions < days && rest.isNotEmpty) {
      final next = nextNewSets(rest, targetVerses: targetVerses);
      verses += next.fold<int>(0, (sum, s) => sum + s.verseCount);
      rest = rest.sublist(next.length);
      portions++;
    }
    return portions == 0 ? 0 : (verses / portions).round();
  }

  /// Average length of a rubʿ, to compare the two pace units.
  static const int _versesPerRub = 26;

  /// The most ayat of old review one day plans. A normal day stays below it;
  /// after a break it spreads the backlog, most overdue first. [old] are the
  /// sets of the old lane; recording a session changes nothing the cap
  /// reads, so the day's plan holds still:
  /// * two review groups and three daily portions (young sets return often);
  /// * a share of everything in the lane, above what its spaced repetition
  ///   asks for (intervals reach 60 days);
  /// * while prior knowledge waits for its first review, the pace of that
  ///   first pass ([firstPassDailyVerses]).
  static int oldReviewCap(
    Iterable<VerseSet> old,
    AppSettings settings,
    DateTime day, {
    int firstPassDailyVerses = 0,
  }) {
    final byRub = settings.paceUnit == PaceUnit.rub;
    final group = byRub ? settings.reviewWindowRubs * _versesPerRub : settings.reviewWindowVerses;
    final daily = byRub ? settings.rubPerDay * _versesPerRub : settings.dailyVerseTarget;
    var cap = 2.0 * group + 3 * daily;
    var firstPass = false;
    for (final s in old) {
      cap += s.verseCount / (s.priorKnowledge ? 40 : 20);
      final before = s.sessionCount - (MemorizationRules.isSameDay(s.lastReviewAt, day) ? 1 : 0);
      if (s.priorKnowledge && before <= 0) firstPass = true;
    }
    if (firstPass) cap += firstPassDailyVerses;
    return cap.ceil();
  }

  /// The ḥizb-pace portion: every not-started set of [sequence] from [from]
  /// on, up to the [rubs]-th quarter after it. In mushaf order that is the
  /// [rubs]-th rubʿ marker (see [newVerseTarget]); in another [order] the
  /// quarters are counted along the sequence. Sets already started in between
  /// — today's, or known from before — are simply left out, so the portion
  /// never runs past the marker.
  static List<VerseSet> nextNewSetsToMarker(
    List<VerseSet> sequence,
    VerseSet from,
    int rubs, {
    MemorizationOrder order = MemorizationOrder.mushaf,
  }) {
    final portion = <VerseSet>[];
    var quarters = 0;
    int? quarter;
    for (var i = sequence.indexWhere((s) => s.id == from.id); i >= 0 && i < sequence.length; i++) {
      final s = sequence[i];
      final q = order.quarterOf(s);
      if (q != quarter) {
        if (quarters == rubs) break;
        quarter = q;
        quarters++;
      }
      if (!s.isStarted) portion.add(s);
    }
    return portion;
  }

  /// The set the day's new portion is measured from: the first one of the
  /// sequence that was not started when [today] began. What is recorded during
  /// the day, in whatever order or surah, does not move it.
  static VerseSet? _newPortionStart(List<VerseSet> sequence, DateTime today) {
    for (final s in sequence) {
      if (!s.isStarted || MemorizationRules.isSameDay(s.startedAt, today)) return s;
    }
    return null;
  }

  /// The repeat queue as it stands on [day]: one that begins later is not
  /// there yet.
  static List<String> queueOn(DateTime day, List<String> repeatQueue, DateTime? repeatFrom) =>
      repeatFrom != null && dateOnly(day).isBefore(dateOnly(repeatFrom)) ? const [] : repeatQueue;

  /// Whether a review of [set] on [day] takes a spaced-repetition step: old
  /// reviews do, and so do repeats of what already left the window (the user
  /// knows it, and it would be due again right after otherwise). A set in the
  /// window is reviewed every day anyway.
  static bool advancesSpacing(
    VerseSet set,
    Iterable<VerseSet> allSets,
    AppSettings settings,
    DateTime day,
  ) =>
      set.isStarted &&
      !MemorizationRules.isSameDay(set.startedAt, dateOnly(day)) &&
      !windowSetIdsAt(allSets, settings, day).contains(set.id);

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
    DateTime? repeatFrom,
  }) {
    if (!set.isStarted || MemorizationRules.isSameDay(set.startedAt, dateOnly(day))) {
      return SessionType.newMemorization;
    }
    if (queueOn(day, repeatQueue, repeatFrom).contains(set.id) || windowSetIdsAt(allSets, settings, day).contains(set.id)) {
      return SessionType.recentReview;
    }
    return SessionType.oldReview;
  }

  /// The part of the repeat queue that belongs to [day]: whatever was
  /// already reviewed today, then pending sets until the review group is
  /// full — `reviewWindowVerses` ayat, or `reviewWindowRubs` quarters (at
  /// least one set).
  static List<VerseSet> repeatChunk(
    List<String> repeatQueue,
    Map<String, VerseSet> byId,
    AppSettings settings,
    DateTime day,
  ) {
    final chunk = <VerseSet>[];
    var verses = 0;
    final rubs = <int>{};
    bool full(VerseSet next) {
      switch (settings.paceUnit) {
        case PaceUnit.ayat:
          return verses >= settings.reviewWindowVerses;
        case PaceUnit.rub:
          return !rubs.contains(_rubOf(next)) && rubs.length >= settings.reviewWindowRubs;
      }
    }

    for (final id in repeatQueue) {
      final s = byId[id];
      if (s == null) continue;
      final doneToday = MemorizationRules.isSameDay(s.lastReviewAt, dateOnly(day));
      if (!doneToday && chunk.isNotEmpty && full(s)) break;
      chunk.add(s);
      verses += s.verseCount;
      rubs.add(_rubOf(s));
    }
    return chunk;
  }

  /// Cuts [sets] into the ranges the plan shows as one task: contiguous
  /// sets of one surah — and, with the ḥizb pace, of one rubʿ — that share
  /// the [done] state. [maxVerses] closes a range once it holds that many
  /// ayat (whole sets, so a range may end a little above it). [dueDate]
  /// gives a set's due date; a range takes the earliest of its sets.
  static List<PlannedTask> group(
    Iterable<VerseSet> sets,
    SessionType lane,
    AppSettings settings, {
    required bool Function(VerseSet set) done,
    DateTime? Function(VerseSet set)? dueDate,
    int? maxVerses,
  }) {
    final ordered = sets.toList()..sort(_mushafCompare);
    final tasks = <PlannedTask>[];
    var run = <VerseSet>[];
    var runVerses = 0;
    var runDone = false;
    DateTime? runDue;

    void close() {
      if (run.isEmpty) return;
      tasks.add(PlannedTask(sets: run, lane: lane, done: runDone, dueDate: runDue));
      run = [];
      runVerses = 0;
      runDue = null;
    }

    for (final s in ordered) {
      final d = done(s);
      final continues = run.isNotEmpty &&
          run.last.surahId == s.surahId &&
          run.last.endVerse + 1 == s.startVerse &&
          runDone == d &&
          (settings.paceUnit != PaceUnit.rub || _rubOf(run.last) == _rubOf(s)) &&
          (maxVerses == null || runVerses < maxVerses);
      if (!continues) {
        close();
        runDone = d;
      }
      run.add(s);
      runVerses += s.verseCount;
      final due = dueDate?.call(s);
      if (due != null && (runDue == null || due.isBefore(runDue!))) runDue = due;
    }
    close();
    return tasks;
  }

  /// Builds the plan for [day] from the current state of [allSets]
  /// (mushaf order, with state applied). While [repeatQueue] holds sets
  /// (a repeat in progress, from [repeatFrom] on) the new lane pauses and the
  /// day's chunk of the queue joins the recent lane. It also waits while the
  /// user has paused it (`newPaused`).
  static DailyPlan buildPlan({
    required DateTime day,
    required List<VerseSet> allSets,
    required AppSettings settings,
    List<String> repeatQueue = const [],
    DateTime? repeatFrom,
    int firstPassDailyVerses = 0,
  }) {
    final today = dateOnly(day);
    repeatQueue = queueOn(today, repeatQueue, repeatFrom);
    bool isToday(DateTime? d) => MemorizationRules.isSameDay(d, today);
    final byId = {for (final s in allSets) s.id: s};
    final repeating = repeatChunk(repeatQueue, byId, settings, today);
    final repeatingIds = {for (final s in repeating) s.id};

    // New lane: what was started today (done), then — on a memorization
    // day, while no repeat is running — the rest of the day's portion.
    final startedToday = allSets.where((s) => isToday(s.startedAt)).toList()
      ..sort(_mushafCompare);
    final startedTodayVerses =
        startedToday.fold<int>(0, (sum, s) => sum + s.verseCount);
    final order = settings.newOrder.on(today);
    final sequence = order.apply(allSets);
    final portionStart = _newPortionStart(sequence, today);
    final List<VerseSet> pendingNew;
    if (portionStart == null || settings.newPaused || repeating.isNotEmpty || !settings.memorizesOn(today)) {
      pendingNew = const [];
    } else if (settings.paceUnit == PaceUnit.rub) {
      pendingNew = nextNewSetsToMarker(sequence, portionStart, settings.rubPerDay, order: order);
    } else {
      pendingNew = nextNewSets(
        sequence,
        targetVerses: newVerseTarget(settings, portionStart),
        alreadyPlannedVerses: startedTodayVerses,
      );
    }
    final newTasks = group(
      [...startedToday, ...pendingNew],
      SessionType.newMemorization,
      settings,
      done: (s) => s.isStarted,
    );
    if (!order.isMushaf) {
      final place = {for (var i = 0; i < sequence.length; i++) sequence[i].id: i};
      newTasks.sort((a, b) => place[a.sets.first.id]!.compareTo(place[b.sets.first.id]!));
    }

    // Recent lane: the window as it stood this morning (sets started today
    // are in the new lane above and join the window tomorrow).
    final window = windowSetIdsAt(allSets, settings, today);
    final recentTasks = group(
      [for (final s in allSets) if (window.contains(s.id) || repeatingIds.contains(s.id)) s],
      SessionType.recentReview,
      settings,
      done: (s) => isToday(s.lastReviewAt),
    );

    // Old lane: due sets most overdue first, up to the day's cap, then those
    // reviewed today. A set reviewed today keeps the place in the queue it had
    // this morning, so the cap falls in the same spot all day.
    // Ayat-pace ranges close at the review-group size so a late catch-up
    // is served in review-group-sized tasks.
    final due = <VerseSet>[];
    final finished = <VerseSet>[];
    final waitingOrDone = <VerseSet>[];
    DateTime dueDate(VerseSet s) => MemorizationRules.dueDate(s, settings.oldReviewCycleDays);
    for (final s in allSets) {
      if (!s.isStarted ||
          window.contains(s.id) ||
          repeatQueue.contains(s.id) ||
          isToday(s.startedAt)) {
        continue;
      }
      if (isToday(s.lastReviewAt)) {
        finished.add(s);
        waitingOrDone.add(s);
        continue;
      }
      waitingOrDone.add(s);
      if (!dueDate(s).isAfter(today)) due.add(s);
    }
    final cap = oldReviewCap(waitingOrDone, settings, today, firstPassDailyVerses: firstPassDailyVerses);
    DateTime dueThisMorning(VerseSet s) =>
        isToday(s.lastReviewAt) ? s.dueBeforeReview ?? today : dueDate(s);
    final queue = [
      ...due,
      for (final s in finished)
        if (!dueThisMorning(s).isAfter(today)) s,
    ]..sort((a, b) {
        final c = dueThisMorning(a).compareTo(dueThisMorning(b));
        return c != 0 ? c : _mushafCompare(a, b);
      });
    var planned = 0;
    final pending = <VerseSet>[];
    var deferred = 0;
    for (final s in queue) {
      final done = isToday(s.lastReviewAt);
      if (planned < cap) {
        if (!done) pending.add(s);
        planned += s.verseCount;
      } else if (!done) {
        deferred += s.verseCount;
      }
    }
    final oldGroupSize = settings.paceUnit == PaceUnit.ayat ? settings.reviewWindowVerses : null;
    final oldPending = group(
      pending,
      SessionType.oldReview,
      settings,
      done: (_) => false,
      dueDate: dueDate,
      maxVerses: oldGroupSize,
    )..sort((a, b) {
        final c = a.dueDate!.compareTo(b.dueDate!);
        return c != 0 ? c : _mushafCompare(a.sets.first, b.sets.first);
      });
    final oldFinished = group(
      finished,
      SessionType.oldReview,
      settings,
      done: (_) => true,
      dueDate: (_) => today,
      maxVerses: oldGroupSize,
    );

    return DailyPlan(
      date: today,
      newTasks: newTasks,
      recentTasks: recentTasks,
      oldTasks: [...oldPending, ...oldFinished],
      deferredVerses: deferred,
    );
  }

  /// Today's plan followed by a projection of the next [days - 1] days that
  /// assumes every planned task is completed with a good quality.
  static List<DailyPlan> buildWeek({
    required DateTime today,
    required List<VerseSet> allSets,
    required AppSettings settings,
    List<String> repeatQueue = const [],
    DateTime? repeatFrom,
    int firstPassDailyVerses = 0,
    int days = 7,
  }) {
    final plans = <DailyPlan>[];
    var simulated = List<VerseSet>.from(allSets);
    var queue = List<String>.from(repeatQueue);
    var day = dateOnly(today);

    for (var i = 0; i < days; i++) {
      final plan = buildPlan(
        day: day,
        allSets: simulated,
        settings: settings,
        repeatQueue: queue,
        repeatFrom: repeatFrom,
        firstPassDailyVerses: firstPassDailyVerses,
      );
      plans.add(plan);

      // Assume the remaining tasks of this day get done, then move on.
      final byId = {for (final s in simulated) s.id: s};
      for (final task in plan.allTasks) {
        if (task.done) continue;
        for (final set in task.sets) {
          byId[set.id] = MemorizationRules.applySession(
            byId[set.id]!,
            at: day.add(const Duration(hours: 12)),
            quality: MemorizationRules.goodQuality + 0.1,
            asOldReview: advancesSpacing(set, simulated, settings, day),
            oldReviewCycleDays: settings.oldReviewCycleDays,
          );
        }
      }
      simulated = [for (final s in simulated) byId[s.id]!];
      // Repeated sets leave the queue once their day is over.
      final reviewedToday = {
        for (final s in simulated)
          if (MemorizationRules.isSameDay(s.lastReviewAt, day)) s.id,
      };
      if (queueOn(day, queue, repeatFrom).isNotEmpty) {
        queue = [for (final id in queue) if (!reviewedToday.contains(id)) id];
      }
      day = MemorizationRules.addDays(day, 1);
    }
    return plans;
  }
}
