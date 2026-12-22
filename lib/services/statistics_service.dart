import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/memorization_session.dart';
import 'package:kottab/models/statistics_model.dart';
import 'package:kottab/models/surah_model.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/services/memorization_rules.dart';

/// Derives every statistic from the verse sets and the session log.
class StatisticsService {
  StatisticsService._();

  static Statistics compute({
    required List<Surah> surahs,
    required List<MemorizationSession> sessions,
    required DateTime now,
  }) {
    var memorizedVerses = 0;
    var inProgressVerses = 0;
    var memorizedSurahs = 0;
    VerseSet? mostReviewed;
    for (final surah in surahs) {
      if (surah.isMemorized) memorizedSurahs++;
      for (final set in surah.verseSets) {
        if (set.status == MemorizationStatus.memorized) {
          memorizedVerses += set.verseCount;
        } else if (set.status == MemorizationStatus.inProgress) {
          inProgressVerses += set.verseCount;
        }
        if (set.reviewCount > 0 &&
            (mostReviewed == null || set.reviewCount > mostReviewed.reviewCount)) {
          mostReviewed = set;
        }
      }
    }

    final byWeekday = <int, int>{for (var d = 1; d <= 7; d++) d: 0};
    var qualitySum = 0.0;
    var reviews = 0;
    final activeDays = <DateTime>{};
    DateTime? last;
    for (final s in sessions) {
      byWeekday[s.date.weekday] = (byWeekday[s.date.weekday] ?? 0) + 1;
      qualitySum += s.quality;
      if (s.type.isReview) reviews++;
      activeDays.add(MemorizationRules.dateOnly(s.date));
      if (last == null || s.date.isAfter(last)) last = s.date;
    }

    final streaks = computeStreaks(activeDays, now);

    return Statistics(
      memorizedVerses: memorizedVerses,
      inProgressVerses: inProgressVerses,
      memorizedSurahs: memorizedSurahs,
      totalSessions: sessions.length,
      totalReviews: reviews,
      sessionsByWeekday: byWeekday,
      mostReviewedSetLabel: mostReviewed == null
          ? ''
          : '${QuranData.getSurahById(mostReviewed.surahId).arabicName} ${mostReviewed.rangeText}',
      mostReviewedSetCount: mostReviewed?.reviewCount ?? 0,
      averageQuality: sessions.isEmpty ? 0.0 : qualitySum / sessions.length,
      currentStreak: streaks.current,
      longestStreak: streaks.longest,
      daysActive: activeDays.length,
      lastActivity: last,
    );
  }

  /// Current streak = consecutive active days ending today, or ending
  /// yesterday when today has no activity yet (so it is not shown as 0
  /// before the first session of the day).
  static ({int current, int longest}) computeStreaks(
    Set<DateTime> activeDays,
    DateTime now,
  ) {
    if (activeDays.isEmpty) return (current: 0, longest: 0);
    final today = MemorizationRules.dateOnly(now);

    var current = 0;
    var cursor = activeDays.contains(today)
        ? today
        : MemorizationRules.addDays(today, -1);
    while (activeDays.contains(cursor)) {
      current++;
      cursor = MemorizationRules.addDays(cursor, -1);
    }

    var longest = 0;
    final sorted = activeDays.toList()..sort();
    var run = 0;
    DateTime? prev;
    for (final d in sorted) {
      if (prev != null && MemorizationRules.daysBetween(prev, d) == 1) {
        run++;
      } else {
        run = 1;
      }
      if (run > longest) longest = run;
      prev = d;
    }
    return (current: current, longest: longest);
  }
}
