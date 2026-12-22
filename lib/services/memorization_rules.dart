import 'package:kottab/models/verse_set_model.dart';

/// Pure state-transition rules for a verse set.
///
/// Quality thresholds (the modal slider snaps to 10 % steps):
/// * `>= goodQuality` (70 %) — a "good" review that counts toward graduation;
/// * `< failQuality` (50 %) — a failed recall: resets the success streak,
///   demotes a memorized set back to "in progress" and resets SM-2;
/// * in between — neutral.
class MemorizationRules {
  MemorizationRules._();

  static const double goodQuality = 0.7;
  static const double failQuality = 0.5;

  /// Consecutive good reviews needed for `inProgress` → `memorized`.
  static const int reviewsToGraduate = 3;

  /// A good review on a day that already had a session of the set has a low
  /// value: it takes this many of them to count as one review.
  static const int repeatsPerReview = 4;

  static const double minEasiness = 1.3;
  static const double initialEasiness = 2.5;

  /// Upper bound for an SM-2 interval; every set is seen at least this often.
  static const int maxIntervalDays = 60;

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Midnight [days] calendar days after [d]. Unlike `add(Duration(days:))`
  /// this is not thrown off by a daylight-saving change in between.
  static DateTime addDays(DateTime d, int days) =>
      DateTime(d.year, d.month, d.day + days);

  /// Calendar days from [from] to [to] (negative when [to] is earlier),
  /// whatever the time of day. Counted in UTC, where every day has 24 hours:
  /// `difference().inDays` loses a day when the clocks go forward.
  static int daysBetween(DateTime from, DateTime to) =>
      DateTime.utc(to.year, to.month, to.day)
          .difference(DateTime.utc(from.year, from.month, from.day))
          .inDays;

  static bool isSameDay(DateTime? a, DateTime? b) =>
      a != null &&
      b != null &&
      a.year == b.year &&
      a.month == b.month &&
      a.day == b.day;

  /// Applies one session to [set] and returns the new state.
  ///
  /// [asOldReview] is true when the set is outside the rolling window (so the
  /// SM-2 schedule advances); recent-lane reviews only update the streak.
  static VerseSet applySession(
    VerseSet set, {
    required DateTime at,
    required double quality,
    required bool asOldReview,
    required int oldReviewCycleDays,
  }) {
    final q = quality.clamp(0.0, 1.0);

    // First contact: the set enters the rolling window.
    if (!set.isStarted) {
      return set.reset().copyWith(
            status: MemorizationStatus.inProgress,
            startedAt: at,
            lastReviewAt: at,
            lastQuality: q,
            sessionCount: 1,
            reviewCount: 0,
            qualitySum: q,
            successStreak: 0,
            easinessFactor: initialEasiness,
            repetitionCount: 0,
            intervalDays: 0,
            clearNextReviewAt: true,
          );
    }

    // Graduation streak.
    // Only the first session of a day counts in full.
    final repeated = isSameDay(set.lastReviewAt, at);
    var streak = set.successStreak;
    var repeats = set.repeatCount;
    if (q >= goodQuality) {
      if (repeated) {
        repeats += 1;
      } else {
        streak += 1;
      }
    } else if (q < failQuality) {
      streak = 0;
      repeats = 0;
    }

    var status = set.status;
    var clearMemorized = false;
    DateTime? memorizedAt;
    if (status == MemorizationStatus.memorized && q < failQuality) {
      // Lapse: back to in-progress until it is re-earned.
      status = MemorizationStatus.inProgress;
      clearMemorized = true;
    } else if (status == MemorizationStatus.inProgress &&
        streak * repeatsPerReview + repeats >= reviewsToGraduate * repeatsPerReview) {
      status = MemorizationStatus.memorized;
      memorizedAt = at;
    }

    // SM-2 — old lane only, one step a day; a failed repeat still resets it.
    var ef = set.easinessFactor;
    var rep = set.repetitionCount;
    var interval = set.intervalDays;
    DateTime? next = set.nextReviewAt;
    if (asOldReview && (!repeated || q < failQuality)) {
      final grade = (q * 5).round().clamp(0, 5);
      if (q >= failQuality) {
        interval = rep == 0 ? oldReviewCycleDays : (interval * ef).ceil();
        interval = interval.clamp(1, maxIntervalDays);
        rep += 1;
      } else {
        rep = 0;
        interval = 1;
      }
      ef = ef + 0.1 - (5 - grade) * (0.08 + (5 - grade) * 0.02);
      if (ef < minEasiness) ef = minEasiness;
      next = addDays(at, interval);
    }

    return set.copyWith(
      status: status,
      memorizedAt: memorizedAt,
      clearMemorizedAt: clearMemorized,
      // Earned in the app now: no longer counts as prior knowledge.
      priorKnowledge: memorizedAt != null ? false : null,
      lastReviewAt: at,
      lastQuality: q,
      reviewCount: set.reviewCount + 1,
      sessionCount: set.sessionCount + 1,
      qualitySum: set.qualitySum + q,
      successStreak: streak,
      repeatCount: repeats,
      easinessFactor: ef,
      repetitionCount: rep,
      intervalDays: interval,
      nextReviewAt: next,
      dueBeforeReview: asOldReview && !repeated ? dueDate(set, oldReviewCycleDays) : null,
    );
  }

  /// When an old-lane set is due: its SM-2 date, or `oldReviewCycleDays`
  /// after its last session when it has not been scheduled yet.
  static DateTime dueDate(VerseSet set, int oldReviewCycleDays) {
    if (set.nextReviewAt != null) return dateOnly(set.nextReviewAt!);
    final base = set.lastReviewAt ?? set.startedAt ?? DateTime.now();
    return addDays(base, oldReviewCycleDays);
  }
}
