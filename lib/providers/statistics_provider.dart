import 'package:flutter/foundation.dart';
import 'package:kottab/models/achievement.dart';
import 'package:kottab/models/memorization_session.dart';
import 'package:kottab/models/statistics_model.dart';
import 'package:kottab/models/user_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/services/memorization_rules.dart';

/// Read-only view over the derived statistics and achievements.
class StatisticsProvider extends ChangeNotifier {
  StatisticsProvider(this._store) {
    _store.addListener(notifyListeners);
  }

  final AppStore _store;

  bool get isLoading => !_store.isLoaded;

  Statistics get statistics => _store.statistics;
  List<Achievement> get achievements => _store.achievements;
  List<Achievement> get unlockedAchievements =>
      _store.achievements.where((a) => a.isUnlocked).toList();
  List<Achievement> get lockedAchievements =>
      _store.achievements.where((a) => !a.isUnlocked).toList();
  List<MemorizationSession> get recentSessions => _store.recentSessions;
  User get user => _store.user;
  bool get isFirstTime => _store.isFirstTime;

  int get memorizedVerses => statistics.memorizedVerses;
  int get inProgressVerses => statistics.inProgressVerses;
  double get memorizedPercentage => statistics.quranPercentage;
  int get memorizedSurahs => statistics.memorizedSurahs;
  int get totalSessions => statistics.totalSessions;
  int get totalReviews => statistics.totalReviews;
  int get currentStreak => statistics.currentStreak;
  int get longestStreak => statistics.longestStreak;
  int get daysActive => statistics.daysActive;
  double get averageQuality => statistics.averageQuality;
  String get mostReviewedSet => statistics.mostReviewedSetLabel;
  int get mostReviewedSetCount => statistics.mostReviewedSetCount;

  /// Sessions per weekday ordered Saturday → Friday (Arabic week).
  List<MapEntry<int, int>> get weeklyPattern {
    const order = [6, 7, 1, 2, 3, 4, 5];
    return [
      for (final d in order) MapEntry(d, statistics.sessionsByWeekday[d] ?? 0),
    ];
  }

  int get maxDailySessions {
    final m = statistics.maxSessionsInAWeekday;
    return m > 0 ? m : 1;
  }

  /// Completion snapshots for the last [days] days (oldest first).
  List<DailyProgress> lastDays(int days) {
    final today = MemorizationRules.dateOnly(_store.now);
    return [
      for (var i = days - 1; i >= 0; i--)
        () {
          final day = MemorizationRules.addDays(today, -i);
          return _store.user.progressOn(day) ??
              DailyProgress(date: day, tasksDone: 0, tasksTotal: 0, versesCovered: 0);
        }(),
    ];
  }

  @override
  void dispose() {
    _store.removeListener(notifyListeners);
    super.dispose();
  }
}
