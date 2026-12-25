import 'dart:math' show min;

import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/memorization_order.dart';
import 'package:kottab/models/memorization_session.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/services/memorization_rules.dart';
import 'package:kottab/services/scheduler.dart';

/// Something to finish: a surah, a chosen part, the whole Quran.
class ForecastGoal {
  final String label;
  final Set<int> surahs;

  const ForecastGoal(this.label, this.surahs);

  bool holds(VerseSet s) => surahs.isEmpty || surahs.contains(s.surahId);

  static const quran = ForecastGoal('القرآن كله', {});

  factory ForecastGoal.surah(int id) =>
      ForecastGoal('سورة ${QuranData.getSurahById(id).arabicName}', {id});

  /// What the user is working towards in [order]: the first chosen part that
  /// is not finished, else the surah that comes next. Null when nothing is
  /// left.
  static ForecastGoal? current(MemorizationOrder order, List<VerseSet> allSets) {
    final parts = [
      if (order.finishFirst != null) ForecastGoal.surah(order.finishFirst!),
      if (order.kind == OrderKind.baqarahThenAmma) ForecastGoal.surah(2),
      if (order.kind == OrderKind.ammaFirst || order.kind == OrderKind.baqarahThenAmma)
        ForecastGoal('جزء عمّ', order.chosenSurahs.toSet().difference({2})),
      if (order.kind == OrderKind.surahs)
        order.surahs.length == 1
            ? ForecastGoal.surah(order.surahs.single)
            : ForecastGoal('السور التي اخترتها', order.surahs.toSet()),
    ];
    final left = order.apply(allSets).where((s) => !s.isStarted);
    for (final part in parts) {
      if (left.any(part.holds)) return part;
    }
    return left.isEmpty ? null : ForecastGoal.surah(left.first.surahId);
  }
}

/// The day each set that is left would be started, day 0 being today.
class Forecast {
  final Map<String, int> _dayOf;
  final List<VerseSet> _left;

  const Forecast._(this._dayOf, this._left);

  /// Days until the first memorization of [goal] is complete, the last one
  /// included; null when nothing of it is left.
  int? daysFor(ForecastGoal goal) {
    int? last;
    for (final s in _left) {
      if (!goal.holds(s)) continue;
      final day = _dayOf[s.id];
      if (day != null && (last == null || day > last)) last = day;
    }
    return last == null ? null : last + 1;
  }
}

/// What the user really did lately.
class PastPace {
  /// Ayat of new material on an average calendar day, days off included.
  final double versesPerDay;

  const PastPace(this.versesPerDay);

  /// Days to [goal] at this pace, in the order the sets are taken.
  int? daysFor(ForecastGoal goal, MemorizationOrder order, List<VerseSet> allSets) {
    var verses = 0;
    int? needed;
    for (final s in order.apply(allSets)) {
      if (s.isStarted) continue;
      verses += s.verseCount;
      if (goal.holds(s)) needed = verses;
    }
    return needed == null ? null : (needed / versesPerDay).ceil();
  }
}

/// «متى أُتمّ الحفظ؟»: two estimates that are never mixed, both for the first
/// memorization. Pure, and always shown rounded.
class ForecastService {
  ForecastService._();

  /// Follows the plan portion by portion, as the scheduler cuts it: over the
  /// memorization days, in the order chosen, after a repeat that is running.
  /// Not "what is left ÷ the daily amount": sets are never split, so an amount
  /// means something else in each part of the Quran. Null when the plan brings
  /// no new material.
  static Forecast? byPlan({
    required DateTime today,
    required List<VerseSet> allSets,
    required AppSettings settings,
    List<String> repeatQueue = const [],
    DateTime? repeatFrom,
  }) {
    if (settings.memorizationDays.isEmpty || settings.newPaused) return null;
    final start = MemorizationRules.dateOnly(today);
    final byId = {for (final s in allSets) s.id: s};
    final dayOf = <String, int>{};
    final allLeft = [for (final s in allSets) if (!s.isStarted) s];

    // Today, as it is planned (part of it may be done).
    final plan = Scheduler.buildPlan(day: start, allSets: allSets, settings: settings, repeatQueue: repeatQueue, repeatFrom: repeatFrom);
    for (final t in plan.newTasks) {
      if (t.done) continue;
      for (final s in t.sets) {
        dayOf[s.id] = 0;
      }
    }
    var queue = [...repeatQueue];
    void finishRepeats(DateTime day) {
      if (Scheduler.queueOn(day, queue, repeatFrom).isEmpty) return;
      queue = _afterRepeat(queue, byId, settings, day);
    }

    finishRepeats(start);

    MemorizationOrder? order;
    var left = const <VerseSet>[];
    var quarters = const <int>[];
    var next = 0;
    for (var i = 1; dayOf.length < allLeft.length; i++) {
      final day = MemorizationRules.addDays(start, i);
      final orderToday = settings.newOrder.on(day);
      if (orderToday != order) {
        order = orderToday;
        left = [];
        quarters = [];
        var quarter = -1;
        int? last;
        // Quarters are counted along everything, known sets included.
        for (final s in order.apply(allSets)) {
          final q = order.quarterOf(s);
          if (q != last) quarter++;
          last = q;
          if (s.isStarted || dayOf.containsKey(s.id)) continue;
          left.add(s);
          quarters.add(quarter);
        }
        next = 0;
      }
      if (Scheduler.queueOn(day, queue, repeatFrom).isNotEmpty) {
        finishRepeats(day);
        continue;
      }
      if (!settings.memorizesOn(day)) continue;
      final int end;
      switch (settings.paceUnit) {
        case PaceUnit.ayat:
          // A set holds at least three ayat: this many cover any target.
          final ahead = left.sublist(next, min(next + AppSettings.maxDailyVerseTarget, left.length));
          end = next + Scheduler.nextNewSets(ahead, targetVerses: settings.dailyVerseTarget).length;
        case PaceUnit.rub:
          var e = next;
          while (e < left.length && quarters[e] < quarters[next] + settings.rubPerDay) {
            e++;
          }
          end = e;
      }
      for (; next < end; next++) {
        dayOf[left[next].id] = i;
      }
    }
    return Forecast._(dayOf, allLeft);
  }

  /// What is left of [queue] when [day] is done: its group is out, and so are
  /// the sets of the window, which are reviewed every day anyway.
  static List<String> _afterRepeat(
    List<String> queue,
    Map<String, VerseSet> byId,
    AppSettings settings,
    DateTime day,
  ) {
    final done = {
      for (final s in Scheduler.repeatChunk(queue, byId, settings, day)) s.id,
      ...Scheduler.windowSetIdsAt(byId.values, settings, day),
    };
    return [for (final id in queue) if (byId.containsKey(id) && !done.contains(id)) id];
  }

  /// Days a repeat still takes, one review group a day.
  static int repeatDays({
    required DateTime from,
    required List<VerseSet> allSets,
    required AppSettings settings,
    required List<String> repeatQueue,
  }) {
    final byId = {for (final s in allSets) s.id: s};
    var queue = repeatQueue;
    var days = 0;
    while (queue.isNotEmpty) {
      queue = _afterRepeat(queue, byId, settings, MemorizationRules.addDays(from, days));
      days++;
    }
    return days;
  }

  /// Days looked back on, days of use before the pace is shown, and days with
  /// new material it takes: less than that says nothing.
  static const int paceDays = 28;
  static const int minDaysOfUse = 14;
  static const int minActiveDays = 4;

  /// Null while there is too little to go by. Known sets do not count: only a
  /// set whose first session is in the log was memorized in the app.
  static PastPace? pastPace({
    required DateTime now,
    required List<MemorizationSession> sessions,
    required List<VerseSet> allSets,
  }) {
    if (sessions.isEmpty) return null;
    final byId = {for (final s in allSets) s.id: s};
    var first = sessions.first.date;
    final activeDays = <DateTime>{};
    final counted = <String>{};
    var verses = 0;
    for (final session in sessions) {
      if (session.date.isBefore(first)) first = session.date;
      final ago = MemorizationRules.daysBetween(session.date, now);
      if (ago < 0 || ago >= paceDays) continue;
      for (final id in session.setIds) {
        final s = byId[id];
        if (s?.startedAt == null || s!.startedAt != session.date || !counted.add(id)) continue;
        verses += s.verseCount;
        activeDays.add(MemorizationRules.dateOnly(session.date));
      }
    }
    final used = MemorizationRules.daysBetween(first, now) + 1;
    if (used < minDaysOfUse || activeDays.length < minActiveDays) return null;
    return PastPace(verses / min(used, paceDays));
  }
}
