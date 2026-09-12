import 'package:flutter/material.dart';
import 'package:kottab/data/quran_divisions.dart';
import 'package:kottab/models/achievement.dart';
import 'package:kottab/models/statistics_model.dart';
import 'package:kottab/models/surah_model.dart';

/// Achievement catalogue and unlock evaluation.
///
/// Memorization achievements reward work done in the app: sets entered as
/// prior knowledge do not count toward them. The "past" badges at the end
/// of the catalogue do recognise prior knowledge.
class AchievementService {
  AchievementService._();

  static const List<AchievementDefinition> definitions = [
    AchievementDefinition(
      id: 'first_session',
      title: 'البداية',
      description: 'سجّلت أول جلسة حفظ',
      icon: Icons.flag,
    ),
    AchievementDefinition(
      id: 'fatiha',
      title: 'الفاتحة',
      description: 'حفظت سورة الفاتحة كاملة',
      icon: Icons.auto_awesome,
    ),
    AchievementDefinition(
      id: 'streak_7',
      title: '٧ أيام متتالية',
      description: 'واظبت على الحفظ أسبوعًا كاملًا',
      icon: Icons.local_fire_department,
    ),
    AchievementDefinition(
      id: 'streak_30',
      title: '٣٠ يومًا متتاليًا',
      description: 'شهر كامل دون انقطاع',
      icon: Icons.emoji_events,
    ),
    AchievementDefinition(
      id: 'reviews_50',
      title: '٥٠ مراجعة',
      description: 'أتممت خمسين جلسة مراجعة',
      icon: Icons.refresh,
    ),
    AchievementDefinition(
      id: 'reviews_100',
      title: '١٠٠ مراجعة',
      description: 'أتممت مئة جلسة مراجعة',
      icon: Icons.autorenew,
    ),
    AchievementDefinition(
      id: 'verses_100',
      title: '١٠٠ آية محفوظة',
      description: 'حفظت مئة آية',
      icon: Icons.bookmark,
    ),
    AchievementDefinition(
      id: 'verses_500',
      title: '٥٠٠ آية محفوظة',
      description: 'حفظت خمسمئة آية',
      icon: Icons.bookmarks,
    ),
    AchievementDefinition(
      id: 'surahs_5',
      title: 'حفظ ٥ سور',
      description: 'خمس سور كاملة في صدرك',
      icon: Icons.menu_book,
    ),
    AchievementDefinition(
      id: 'juz_amma',
      title: 'جزء عمّ',
      description: 'حفظت جزء عمّ كاملًا',
      icon: Icons.star,
    ),
    // Badges that recognise what the user brought with them.
    AchievementDefinition(
      id: 'prior_start',
      title: 'بداية من رصيد',
      description: 'بدأت بما تحفظه من قبل، فحُسب لك وصار يُراجَع',
      icon: Icons.library_add_check,
    ),
    AchievementDefinition(
      id: 'juz_5_any',
      title: 'خمسة أجزاء',
      description: 'خمسة أجزاء كاملة في صدرك، بحفظك السابق أو في التطبيق',
      icon: Icons.layers,
    ),
    AchievementDefinition(
      id: 'juz_15_any',
      title: 'نصف القرآن',
      description: 'خمسة عشر جزءًا كاملة في صدرك',
      icon: Icons.workspace_premium,
    ),
  ];

  /// Ajzāʾ whose every set is memorized, whatever the source (a juz starts
  /// on a rubʿ marker, so no set straddles a juz boundary; the range check
  /// keeps this true whatever the division).
  static int completeJuzCount(List<Surah> surahs) {
    final incomplete = <int>{};
    var anyMemorized = false;
    for (final surah in surahs) {
      for (final set in surah.verseSets) {
        final from = QuranDivisions.juzOf(set.surahId, set.startVerse);
        final to = QuranDivisions.juzOf(set.surahId, set.endVerse);
        if (set.isMemorized) {
          anyMemorized = true;
        } else {
          for (var j = from; j <= to; j++) {
            incomplete.add(j);
          }
        }
      }
    }
    if (!anyMemorized) return 0;
    return QuranDivisions.juzCount - incomplete.length;
  }

  /// Evaluates all achievements. [unlockedAt] holds previously persisted
  /// unlock dates so they stay stable; new unlocks get [now].
  static List<Achievement> evaluate({
    required Statistics stats,
    required List<Surah> surahs,
    required Map<String, DateTime> unlockedAt,
    required DateTime now,
  }) {
    // Work done in the app: prior-knowledge sets are left out.
    final memorizedSurahIds = {
      for (final s in surahs)
        if (s.isMemorized && s.verseSets.every((v) => !v.priorKnowledge)) s.id,
    };
    var appVerses = 0;
    var anyPrior = false;
    for (final s in surahs) {
      for (final v in s.verseSets) {
        if (v.priorKnowledge) anyPrior = true;
        if (v.isMemorized && !v.priorKnowledge) appVerses += v.verseCount;
      }
    }
    const juzAmmaTotal = 114 - 78 + 1;
    final juzAmmaDone =
        memorizedSurahIds.where((id) => id >= 78).length;
    final completeJuz = completeJuzCount(surahs);

    double progressFor(String id) {
      switch (id) {
        case 'first_session':
          return stats.totalSessions > 0 ? 1 : 0;
        case 'fatiha':
          return memorizedSurahIds.contains(1) ? 1 : 0;
        case 'streak_7':
          return stats.longestStreak / 7;
        case 'streak_30':
          return stats.longestStreak / 30;
        case 'reviews_50':
          return stats.totalReviews / 50;
        case 'reviews_100':
          return stats.totalReviews / 100;
        case 'verses_100':
          return appVerses / 100;
        case 'verses_500':
          return appVerses / 500;
        case 'surahs_5':
          return memorizedSurahIds.length / 5;
        case 'juz_amma':
          return juzAmmaDone / juzAmmaTotal;
        case 'prior_start':
          return anyPrior ? 1 : 0;
        case 'juz_5_any':
          return completeJuz / 5;
        case 'juz_15_any':
          return completeJuz / 15;
        default:
          return 0;
      }
    }

    return [
      for (final d in definitions)
        () {
          final p = progressFor(d.id).clamp(0.0, 1.0);
          final date = unlockedAt[d.id] ?? (p >= 1.0 ? now : null);
          return Achievement(definition: d, unlockedAt: date, progress: date != null ? 1.0 : p);
        }(),
    ];
  }
}
