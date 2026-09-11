/// Snapshot of one day's plan completion. Written every time a session is
/// recorded, so past days keep the completion they actually reached.
class DailyProgress {
  final DateTime date;
  final int tasksDone;
  final int tasksTotal;
  final int versesCovered;

  const DailyProgress({
    required this.date,
    required this.tasksDone,
    required this.tasksTotal,
    required this.versesCovered,
  });

  /// 0.0 – 1.0 completion of that day's plan.
  double get progress =>
      tasksTotal == 0 ? 0.0 : (tasksDone / tasksTotal).clamp(0.0, 1.0);

  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'tasksDone': tasksDone,
        'tasksTotal': tasksTotal,
        'versesCovered': versesCovered,
      };

  factory DailyProgress.fromJson(Map<String, dynamic> json) {
    return DailyProgress(
      date: DateTime.parse(json['date'] as String),
      tasksDone: json['tasksDone'] as int? ?? 0,
      tasksTotal: json['tasksTotal'] as int? ?? 0,
      versesCovered: json['versesCovered'] as int? ?? 0,
    );
  }
}

/// The (single, local) user profile.
class User {
  final String id;
  final String name;
  final DateTime createdAt;

  /// One entry per day with activity, newest last.
  final List<DailyProgress> dailyProgress;

  const User({
    required this.id,
    required this.createdAt,
    this.name = '',
    this.dailyProgress = const [],
  });

  factory User.create({DateTime? now}) {
    final t = now ?? DateTime.now();
    return User(id: t.millisecondsSinceEpoch.toString(), createdAt: t);
  }

  DailyProgress? progressOn(DateTime day) {
    for (final p in dailyProgress) {
      if (p.date.year == day.year &&
          p.date.month == day.month &&
          p.date.day == day.day) {
        return p;
      }
    }
    return null;
  }

  /// Replaces (or adds) the snapshot for [snapshot.date].
  User withDailyProgress(DailyProgress snapshot) {
    final list = dailyProgress
        .where((p) =>
            !(p.date.year == snapshot.date.year &&
                p.date.month == snapshot.date.month &&
                p.date.day == snapshot.date.day))
        .toList()
      ..add(snapshot)
      ..sort((a, b) => a.date.compareTo(b.date));
    return copyWith(dailyProgress: list);
  }

  User copyWith({
    String? name,
    List<DailyProgress>? dailyProgress,
  }) {
    return User(
      id: id,
      createdAt: createdAt,
      name: name ?? this.name,
      dailyProgress: dailyProgress ?? this.dailyProgress,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'createdAt': createdAt.toIso8601String(),
        'dailyProgress': dailyProgress.map((p) => p.toJson()).toList(),
      };

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] as String? ?? DateTime.now().millisecondsSinceEpoch.toString(),
      name: json['name'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.tryParse(json['lastActivity'] as String? ?? '') ??
          DateTime.now(),
      dailyProgress: (json['dailyProgress'] as List?)
              ?.map((e) => DailyProgress.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }
}
