import 'package:kottab/services/memorization_rules.dart';

/// Memorization status of a verse set.
enum MemorizationStatus {
  notStarted,
  inProgress,
  memorized;

  String get label {
    switch (this) {
      case MemorizationStatus.notStarted:
        return 'لم يبدأ بعد';
      case MemorizationStatus.inProgress:
        return 'قيد الحفظ';
      case MemorizationStatus.memorized:
        return 'محفوظ';
    }
  }
}

/// A fixed range of ayat inside one surah together with its full
/// memorization state. This is the unit the whole engine works on.
///
/// Identity (`id`, `surahId`, `startVerse`, `endVerse`) comes from
/// [QuranData]; everything else is state that is persisted per set.
class VerseSet {
  /// Format: `"surahId:startVerse-endVerse"`, e.g. `"2:10-17"`.
  final String id;
  final int surahId;
  final int startVerse;
  final int endVerse;

  final MemorizationStatus status;

  /// When the first (new-memorization) session was recorded.
  final DateTime? startedAt;

  /// When the set graduated to [MemorizationStatus.memorized].
  final DateTime? memorizedAt;

  /// Last session of any kind.
  final DateTime? lastReviewAt;
  final double? lastQuality;

  /// Number of sessions after the first one.
  final int reviewCount;

  /// Number of sessions including the first one.
  final int sessionCount;

  /// Sum of qualities over all sessions (for the running average).
  final double qualitySum;

  /// Consecutive reviews rated "good" since the set was (re)started.
  final int successStreak;

  /// Good reviews repeated on a day that already had a session. Each is
  /// worth only `1 / MemorizationRules.repeatsPerReview` of a review.
  final int repeatCount;

  // SM-2 state — only advanced by old-lane (مراجعة بعيدة) reviews.
  final double easinessFactor;
  final int repetitionCount;
  final int intervalDays;
  final DateTime? nextReviewAt;

  /// When the set was due before its latest old review, so the plan of that
  /// day can still place it.
  final DateTime? dueBeforeReview;

  /// Memorized before using the app (entered in the prior-knowledge
  /// wizard) rather than through sessions. Cleared when the set is earned
  /// again in the app after a lapse.
  final bool priorKnowledge;

  /// The progress the set had in the app when it was marked as prior
  /// knowledge; unmarking it brings this back.
  final VerseSet? beforePrior;

  const VerseSet({
    required this.id,
    required this.surahId,
    required this.startVerse,
    required this.endVerse,
    this.status = MemorizationStatus.notStarted,
    this.startedAt,
    this.memorizedAt,
    this.lastReviewAt,
    this.lastQuality,
    this.reviewCount = 0,
    this.sessionCount = 0,
    this.qualitySum = 0.0,
    this.successStreak = 0,
    this.repeatCount = 0,
    this.easinessFactor = 2.5,
    this.repetitionCount = 0,
    this.intervalDays = 0,
    this.nextReviewAt,
    this.dueBeforeReview,
    this.priorKnowledge = false,
    this.beforePrior,
  });

  /// A set that has never been touched.
  factory VerseSet.fresh({
    required int surahId,
    required int startVerse,
    required int endVerse,
  }) {
    return VerseSet(
      id: makeId(surahId, startVerse, endVerse),
      surahId: surahId,
      startVerse: startVerse,
      endVerse: endVerse,
    );
  }

  static String makeId(int surahId, int startVerse, int endVerse) =>
      '$surahId:$startVerse-$endVerse';

  int get verseCount => endVerse - startVerse + 1;

  String get rangeText => '$startVerse-$endVerse';

  bool get isStarted => status != MemorizationStatus.notStarted;

  bool get isMemorized => status == MemorizationStatus.memorized;

  double get averageQuality =>
      sessionCount == 0 ? 0.0 : qualitySum / sessionCount;

  /// The graduation streak with the repeats of a day at their low value.
  double get graduationPoints =>
      successStreak + repeatCount / MemorizationRules.repeatsPerReview;

  /// 0.0 – 1.0 progress toward "memorized" (see [MemorizationRules]).
  double progress(int reviewsToGraduate) {
    switch (status) {
      case MemorizationStatus.notStarted:
        return 0.0;
      case MemorizationStatus.inProgress:
        return (graduationPoints / reviewsToGraduate).clamp(0.0, 1.0);
      case MemorizationStatus.memorized:
        return 1.0;
    }
  }

  /// Copy identity only — used when the stored state must be discarded.
  VerseSet reset() => VerseSet(
        id: id,
        surahId: surahId,
        startVerse: startVerse,
        endVerse: endVerse,
      );

  /// This state on the identity (id and range) of [other] — used when a
  /// stored set from an older division is carried over to the current one.
  VerseSet withIdentityOf(VerseSet other) => VerseSet(
        id: other.id,
        surahId: other.surahId,
        startVerse: other.startVerse,
        endVerse: other.endVerse,
        status: status,
        startedAt: startedAt,
        memorizedAt: memorizedAt,
        lastReviewAt: lastReviewAt,
        lastQuality: lastQuality,
        reviewCount: reviewCount,
        sessionCount: sessionCount,
        qualitySum: qualitySum,
        successStreak: successStreak,
        repeatCount: repeatCount,
        easinessFactor: easinessFactor,
        repetitionCount: repetitionCount,
        intervalDays: intervalDays,
        nextReviewAt: nextReviewAt,
        dueBeforeReview: dueBeforeReview,
        priorKnowledge: priorKnowledge,
        beforePrior: beforePrior?.withIdentityOf(other),
      );

  VerseSet copyWith({
    MemorizationStatus? status,
    DateTime? startedAt,
    DateTime? memorizedAt,
    bool clearMemorizedAt = false,
    DateTime? lastReviewAt,
    double? lastQuality,
    int? reviewCount,
    int? sessionCount,
    double? qualitySum,
    int? successStreak,
    int? repeatCount,
    double? easinessFactor,
    int? repetitionCount,
    int? intervalDays,
    DateTime? nextReviewAt,
    bool clearNextReviewAt = false,
    DateTime? dueBeforeReview,
    bool? priorKnowledge,
    VerseSet? beforePrior,
  }) {
    return VerseSet(
      id: id,
      surahId: surahId,
      startVerse: startVerse,
      endVerse: endVerse,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
      memorizedAt: clearMemorizedAt ? null : (memorizedAt ?? this.memorizedAt),
      lastReviewAt: lastReviewAt ?? this.lastReviewAt,
      lastQuality: lastQuality ?? this.lastQuality,
      reviewCount: reviewCount ?? this.reviewCount,
      sessionCount: sessionCount ?? this.sessionCount,
      qualitySum: qualitySum ?? this.qualitySum,
      successStreak: successStreak ?? this.successStreak,
      repeatCount: repeatCount ?? this.repeatCount,
      easinessFactor: easinessFactor ?? this.easinessFactor,
      repetitionCount: repetitionCount ?? this.repetitionCount,
      intervalDays: intervalDays ?? this.intervalDays,
      nextReviewAt:
          clearNextReviewAt ? null : (nextReviewAt ?? this.nextReviewAt),
      dueBeforeReview: dueBeforeReview ?? this.dueBeforeReview,
      priorKnowledge: priorKnowledge ?? this.priorKnowledge,
      beforePrior: beforePrior ?? this.beforePrior,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'surahId': surahId,
        'startVerse': startVerse,
        'endVerse': endVerse,
        'status': status.name,
        'startedAt': startedAt?.toIso8601String(),
        'memorizedAt': memorizedAt?.toIso8601String(),
        'lastReviewAt': lastReviewAt?.toIso8601String(),
        'lastQuality': lastQuality,
        'reviewCount': reviewCount,
        'sessionCount': sessionCount,
        'qualitySum': qualitySum,
        'successStreak': successStreak,
        if (repeatCount > 0) 'repeatCount': repeatCount,
        'easinessFactor': easinessFactor,
        'repetitionCount': repetitionCount,
        'intervalDays': intervalDays,
        'nextReviewAt': nextReviewAt?.toIso8601String(),
        if (dueBeforeReview != null) 'dueBefore': dueBeforeReview!.toIso8601String(),
        if (priorKnowledge) 'prior': true,
        if (priorKnowledge && beforePrior != null) 'beforePrior': beforePrior!.toJson(),
      };

  factory VerseSet.fromJson(Map<String, dynamic> json) {
    DateTime? date(String key) =>
        json[key] == null ? null : DateTime.tryParse(json[key] as String);
    return VerseSet(
      id: json['id'] as String,
      surahId: json['surahId'] as int,
      startVerse: json['startVerse'] as int,
      endVerse: json['endVerse'] as int,
      status: MemorizationStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => MemorizationStatus.notStarted,
      ),
      startedAt: date('startedAt'),
      memorizedAt: date('memorizedAt'),
      lastReviewAt: date('lastReviewAt'),
      lastQuality: (json['lastQuality'] as num?)?.toDouble(),
      reviewCount: json['reviewCount'] as int? ?? 0,
      sessionCount: json['sessionCount'] as int? ?? 0,
      qualitySum: (json['qualitySum'] as num?)?.toDouble() ?? 0.0,
      successStreak: json['successStreak'] as int? ?? 0,
      repeatCount: json['repeatCount'] as int? ?? 0,
      easinessFactor: (json['easinessFactor'] as num?)?.toDouble() ?? 2.5,
      repetitionCount: json['repetitionCount'] as int? ?? 0,
      intervalDays: json['intervalDays'] as int? ?? 0,
      nextReviewAt: date('nextReviewAt'),
      dueBeforeReview: date('dueBefore'),
      priorKnowledge: json['prior'] as bool? ?? false,
      beforePrior: json['beforePrior'] == null
          ? null
          : VerseSet.fromJson(json['beforePrior'] as Map<String, dynamic>),
    );
  }

  @override
  String toString() => 'VerseSet($id ${status.name})';
}
