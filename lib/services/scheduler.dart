import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/daily_plan.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/services/memorization_rules.dart';

/// Pure planning logic: "Spaced repetition with a rolling review window".
///
/// * **New** (حفظ جديد): the next not-started sets in mushaf order, as many as
///   fit in `dailyVerseTarget` ayat (always at least one when nothing was
///   started today).
/// * **Recent** (مراجعة قريبة): every set inside the rolling window — the most
///   recently started `reviewWindowVerses` ayat — is reviewed every day.
/// * **Old** (مراجعة بعيدة): sets that left the window come due on their SM-2
///   date, whose base interval is `oldReviewCycleDays`.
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

  /// Next not-started sets in mushaf order that fit the daily target on top
  /// of [alreadyPlannedVerses]. Always returns at least one set when nothing
  /// was planned yet (and one exists).
  static List<VerseSet> nextNewSets(
    List<VerseSet> allSets, {
    required int dailyVerseTarget,
    int alreadyPlannedVerses = 0,
  }) {
    final result = <VerseSet>[];
    var planned = alreadyPlannedVerses;
    var any = alreadyPlannedVerses > 0;
    for (final set in allSets) {
      if (set.isStarted) continue;
      final fits = planned + set.verseCount <= dailyVerseTarget;
      if (fits || !any) {
        result.add(set);
        planned += set.verseCount;
        any = true;
      } else {
        break;
      }
    }
    return result;
  }

  /// The lane a set belongs to right now (for pre-filling the session modal).
  static SessionType laneFor(
    VerseSet set,
    Iterable<VerseSet> allSets,
    AppSettings settings,
  ) {
    if (!set.isStarted) return SessionType.newMemorization;
    if (windowSetIds(allSets, settings.reviewWindowVerses).contains(set.id)) {
      return SessionType.recentReview;
    }
    return SessionType.oldReview;
  }

  /// Builds the plan for [day] from the current state of [allSets]
  /// (mushaf order, with state applied).
  static DailyPlan buildPlan({
    required DateTime day,
    required List<VerseSet> allSets,
    required AppSettings settings,
  }) {
    final today = dateOnly(day);
    bool isToday(DateTime? d) => MemorizationRules.isSameDay(d, today);

    // New lane.
    final startedToday = allSets.where((s) => isToday(s.startedAt)).toList()
      ..sort(_mushafCompare);
    final startedTodayVerses =
        startedToday.fold<int>(0, (sum, s) => sum + s.verseCount);
    final newTasks = <PlannedTask>[
      for (final s in startedToday)
        PlannedTask(set: s, lane: SessionType.newMemorization, done: true),
      for (final s in nextNewSets(
        allSets,
        dailyVerseTarget: settings.dailyVerseTarget,
        alreadyPlannedVerses: startedTodayVerses,
      ))
        PlannedTask(set: s, lane: SessionType.newMemorization, done: false),
    ];

    // Recent lane.
    final window = windowSetIds(allSets, settings.reviewWindowVerses);
    final recentTasks = <PlannedTask>[
      for (final s in allSets)
        if (window.contains(s.id) && !isToday(s.startedAt))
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
      if (!s.isStarted || window.contains(s.id) || isToday(s.startedAt)) {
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
    int days = 7,
  }) {
    final plans = <DailyPlan>[];
    var simulated = List<VerseSet>.from(allSets);
    var day = dateOnly(today);

    for (var i = 0; i < days; i++) {
      final plan = buildPlan(day: day, allSets: simulated, settings: settings);
      plans.add(plan);

      // Assume the remaining tasks of this day get done, then move on.
      final byId = {for (final s in simulated) s.id: s};
      final windowIds = windowSetIds(simulated, settings.reviewWindowVerses);
      for (final task in plan.allTasks) {
        if (task.done) continue;
        final current = byId[task.set.id]!;
        byId[task.set.id] = MemorizationRules.applySession(
          current,
          at: day.add(const Duration(hours: 12)),
          quality: MemorizationRules.goodQuality + 0.1,
          asOldReview: current.isStarted && !windowIds.contains(current.id),
          oldReviewCycleDays: settings.oldReviewCycleDays,
        );
      }
      simulated = [for (final s in simulated) byId[s.id]!];
      day = day.add(const Duration(days: 1));
    }
    return plans;
  }
}
