import 'package:kottab/services/memorization_rules.dart';

/// The user's answer to «وصلت إلى سورة … هل تراجع ما تحفظه منها أولًا؟».
enum ReachDecision {
  /// The known part is repeated first (queued at the review-window pace,
  /// new material pauses until it is done).
  repeatFirst,

  /// New memorization continues from the first unknown set right away.
  continueNew,

  /// Never asked: the surah holds the starting point, and its known tail
  /// was seeded into the rolling window on day one.
  windowSeed;

  static ReachDecision? fromName(String? name) {
    for (final d in values) {
      if (d.name == name) return d;
    }
    return null;
  }
}

/// What the user already memorized before using the app, as entered in the
/// onboarding wizard or corrected later from the settings, plus the state
/// of the "repeat on reach" rule.
class PriorKnowledge {
  /// Surah id → last known ayah (the surah's ayah count for a whole surah).
  /// Only whole verse sets count; the engine snaps the value down.
  final Map<int, int> knownUpTo;

  /// When the wizard was last confirmed.
  final DateTime? updatedAt;

  /// Surahs the reach question has been settled for.
  final Map<int, ReachDecision> reachDecisions;

  /// Set ids still to be repeated (mushaf order) after «راجع ما تحفظه أولًا»,
  /// and when they were queued. Sets reviewed on a later day are pruned by
  /// the store on the next day change.
  final List<String> repeatQueue;
  final DateTime? repeatQueuedAt;

  /// How many days the first review of everything known takes, as chosen in
  /// the wizard; null = one review group a day.
  final int? firstPassDays;

  /// Ayat an average day of that first pass brings (see `Scheduler.oldReviewCap`).
  final int firstPassDailyVerses;

  const PriorKnowledge({
    this.knownUpTo = const {},
    this.updatedAt,
    this.reachDecisions = const {},
    this.repeatQueue = const [],
    this.repeatQueuedAt,
    this.firstPassDays,
    this.firstPassDailyVerses = 0,
  });

  static const none = PriorKnowledge();

  bool get isEmpty => knownUpTo.isEmpty;

  bool get isRepeating => repeatQueue.isNotEmpty;

  PriorKnowledge copyWith({
    Map<int, int>? knownUpTo,
    DateTime? updatedAt,
    Map<int, ReachDecision>? reachDecisions,
    List<String>? repeatQueue,
    DateTime? repeatQueuedAt,
    bool clearRepeatQueuedAt = false,
  }) {
    return PriorKnowledge(
      knownUpTo: knownUpTo ?? this.knownUpTo,
      updatedAt: updatedAt ?? this.updatedAt,
      reachDecisions: reachDecisions ?? this.reachDecisions,
      repeatQueue: repeatQueue ?? this.repeatQueue,
      repeatQueuedAt: clearRepeatQueuedAt ? null : (repeatQueuedAt ?? this.repeatQueuedAt),
      firstPassDays: firstPassDays,
      firstPassDailyVerses: firstPassDailyVerses,
    );
  }

  Map<String, dynamic> toJson() => {
        'version': 1,
        'updatedAt': updatedAt?.toIso8601String(),
        'surahs': {for (final e in knownUpTo.entries) '${e.key}': e.value},
        'reachDecisions': {for (final e in reachDecisions.entries) '${e.key}': e.value.name},
        'repeatQueue': repeatQueue,
        'repeatQueuedAt': repeatQueuedAt?.toIso8601String(),
        if (firstPassDays != null) 'firstPassDays': firstPassDays,
        if (firstPassDailyVerses > 0) 'firstPassDailyVerses': firstPassDailyVerses,
      };

  factory PriorKnowledge.fromJson(Map<String, dynamic> json) {
    final known = <int, int>{};
    (json['surahs'] as Map<String, dynamic>? ?? const {}).forEach((k, v) {
      final surah = int.tryParse(k);
      if (surah != null && v is int && v > 0) known[surah] = v;
    });
    final decisions = <int, ReachDecision>{};
    (json['reachDecisions'] as Map<String, dynamic>? ?? const {}).forEach((k, v) {
      final surah = int.tryParse(k);
      final d = ReachDecision.fromName(v as String?);
      if (surah != null && d != null) decisions[surah] = d;
    });
    DateTime? date(String key) =>
        json[key] == null ? null : DateTime.tryParse(json[key] as String);
    return PriorKnowledge(
      knownUpTo: known,
      updatedAt: date('updatedAt'),
      reachDecisions: decisions,
      repeatQueue: [for (final id in (json['repeatQueue'] as List? ?? const [])) id as String],
      repeatQueuedAt: date('repeatQueuedAt'),
      firstPassDays: json['firstPassDays'] as int?,
      firstPassDailyVerses: json['firstPassDailyVerses'] as int? ?? 0,
    );
  }

  /// True when [id]'s set was reviewed on a day after it was queued and
  /// before [today] — i.e. its repeat is done and it can leave the queue.
  bool repeatDone(DateTime? lastReviewAt, DateTime today) {
    if (lastReviewAt == null || repeatQueuedAt == null) return false;
    if (lastReviewAt.isBefore(repeatQueuedAt!)) return false;
    return lastReviewAt.isBefore(MemorizationRules.dateOnly(today));
  }
}
