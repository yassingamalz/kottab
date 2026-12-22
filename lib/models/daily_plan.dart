import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/services/memorization_rules.dart';

/// One item of a day's plan: a continuous range of one surah — one or
/// more contiguous verse sets — to work on in a given lane. Tapping it
/// records a single session over the whole range.
class PlannedTask {
  /// The sets of the range, in mushaf order; contiguous, one surah.
  final List<VerseSet> sets;
  final SessionType lane;

  /// True when every set of the range was covered by a session recorded
  /// on the plan's day.
  final bool done;

  /// For old-lane tasks: the earliest date a set of the range became due
  /// (may be in the past).
  final DateTime? dueDate;

  PlannedTask({
    required this.sets,
    required this.lane,
    required this.done,
    this.dueDate,
  }) : assert(sets.isNotEmpty);

  int get surahId => sets.first.surahId;
  int get startVerse => sets.first.startVerse;
  int get endVerse => sets.last.endVerse;

  /// `"surah:start-end"` of the whole range (a set id when it is one set).
  String get id => VerseSet.makeId(surahId, startVerse, endVerse);

  int get verseCount => endVerse - startVerse + 1;

  bool covers(String setId) => sets.any((s) => s.id == setId);

  /// Days this task is overdue (0 when due today or not applicable).
  int overdueDays(DateTime today) {
    if (dueDate == null) return 0;
    final d = MemorizationRules.daysBetween(dueDate!, today);
    return d > 0 ? d : 0;
  }
}

/// The three lanes for one calendar day.
class DailyPlan {
  final DateTime date;
  final List<PlannedTask> newTasks;
  final List<PlannedTask> recentTasks;
  final List<PlannedTask> oldTasks;

  /// Overdue ayat left for the following days by the day's review cap
  /// (`Scheduler.oldReviewCap`).
  final int deferredVerses;

  const DailyPlan({
    required this.date,
    this.newTasks = const [],
    this.recentTasks = const [],
    this.oldTasks = const [],
    this.deferredVerses = 0,
  });

  List<PlannedTask> get allTasks => [...newTasks, ...recentTasks, ...oldTasks];

  List<PlannedTask> tasksFor(SessionType lane) {
    switch (lane) {
      case SessionType.newMemorization:
        return newTasks;
      case SessionType.recentReview:
        return recentTasks;
      case SessionType.oldReview:
        return oldTasks;
    }
  }

  int get totalTasks => allTasks.length;

  int get doneTasks => allTasks.where((t) => t.done).length;

  bool get isEmpty => totalTasks == 0;

  bool get isComplete => totalTasks > 0 && doneTasks == totalTasks;

  /// 0.0 – 1.0 completion of the whole day.
  double get progress => totalTasks == 0 ? 0.0 : doneTasks / totalTasks;

  /// Completion of a single lane (1.0 when the lane has no tasks).
  double laneProgress(SessionType lane) {
    final tasks = tasksFor(lane);
    if (tasks.isEmpty) return 0.0;
    return tasks.where((t) => t.done).length / tasks.length;
  }

  int laneVerses(SessionType lane, {bool doneOnly = false}) => tasksFor(lane)
      .where((t) => !doneOnly || t.done)
      .fold(0, (sum, t) => sum + t.verseCount);

  /// Ayat covered by sessions today, across all lanes.
  int get versesDone => allTasks.where((t) => t.done).fold(0, (s, t) => s + t.verseCount);

  int get versesTotal => allTasks.fold(0, (s, t) => s + t.verseCount);
}
