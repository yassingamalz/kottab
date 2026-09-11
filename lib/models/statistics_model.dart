/// Derived statistics. Never persisted — recomputed from the verse sets and
/// the session log by [StatisticsService].
class Statistics {
  static const int quranVerseCount = 6236;

  /// Ayat in sets with status `memorized`.
  final int memorizedVerses;

  /// Ayat in sets with status `inProgress`.
  final int inProgressVerses;
  final int memorizedSurahs;
  final int totalSessions;
  final int totalReviews;

  /// Session counts keyed by [DateTime.weekday] (1 = Monday … 7 = Sunday).
  final Map<int, int> sessionsByWeekday;
  final String mostReviewedSetLabel;
  final int mostReviewedSetCount;

  /// Average quality over all sessions, 0.0 – 1.0.
  final double averageQuality;
  final int currentStreak;
  final int longestStreak;
  final int daysActive;
  final DateTime? lastActivity;

  const Statistics({
    this.memorizedVerses = 0,
    this.inProgressVerses = 0,
    this.memorizedSurahs = 0,
    this.totalSessions = 0,
    this.totalReviews = 0,
    this.sessionsByWeekday = const {},
    this.mostReviewedSetLabel = '',
    this.mostReviewedSetCount = 0,
    this.averageQuality = 0.0,
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.daysActive = 0,
    this.lastActivity,
  });

  /// Fraction of the Quran memorized (memorized sets only).
  double get quranPercentage => memorizedVerses / quranVerseCount;

  int get maxSessionsInAWeekday =>
      sessionsByWeekday.values.fold(0, (m, v) => v > m ? v : m);
}
