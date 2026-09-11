import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/verse_set_model.dart';

/// One item of a day's plan: a verse set to work on in a given lane.
class PlannedTask {
  final VerseSet set;
  final SessionType lane;

  /// True when a session covering this set was recorded on the plan's day.
  final bool done;

  /// For old-lane tasks: the date the set became due (may be in the past).
  final DateTime? dueDate;

  const PlannedTask({
    required this.set,
    required this.lane,
    required this.done,
    this.dueDate,
  });

  int get verseCount => set.verseCount;

  /// Days this task is overdue (0 when due today or not applicable).
  int overdueDays(DateTime today) {
    if (dueDate == null) return 0;
    final d = today.difference(dueDate!).inDays;
    return d > 0 ? d : 0;
  }
}

/// The three lanes for one calendar day.
class DailyPlan {
  final DateTime date;
  final List<PlannedTask> newTasks;
  final List<PlannedTask> recentTasks;
  final List<PlannedTask> oldTasks;

  const DailyPlan({
    required this.date,
    this.newTasks = const [],
    this.recentTasks = const [],
    this.oldTasks = const [],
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
