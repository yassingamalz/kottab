import 'package:flutter/material.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/schedule_provider.dart';
import 'package:kottab/providers/settings_provider.dart';
import 'package:kottab/providers/statistics_provider.dart';
import 'package:kottab/screens/achievements_screen.dart';
import 'package:kottab/screens/activity_detail_screen.dart';
import 'package:kottab/screens/weekly_detail_screen.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/widgets/plan/station_sheet.dart';
import 'package:kottab/widgets/home/achievement_row.dart';
import 'package:kottab/widgets/home/activity_timeline.dart';
import 'package:kottab/widgets/home/hero_section.dart';
import 'package:kottab/widgets/home/stat_card.dart';
import 'package:kottab/widgets/home/today_focus.dart';
import 'package:kottab/widgets/home/weekly_progress.dart';
import 'package:kottab/widgets/sessions/session_modal_launcher.dart';
import 'package:provider/provider.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final schedule = context.watch<ScheduleProvider>();
    final stats = context.watch<StatisticsProvider>();
    final settings = context.watch<SettingsProvider>();
    final now = context.read<AppStore>().now;
    final plan = schedule.todayPlan;
    final s = stats.statistics;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: RefreshIndicator(
        onRefresh: () async => schedule.refresh(),
        child: ListView(
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            HeroSection(
              plan: plan,
              streak: s.currentStreak,
              memorizedPercentage: s.quranPercentage,
              userName: settings.user.name,
              today: now,
            ),
            const SizedBox(height: 8),
            if (context.watch<AppStore>().settings.newPaused) const PausedCard(),
            TodayFocus(
              plan: plan,
              tomorrow: schedule.tomorrowPlan,
              onTaskTap: (task) => startSessionForTask(context, task),
            ),
            const SizedBox(height: 8),
            WeeklyProgress(
              days: stats.lastDays(7),
              today: now,
              onViewAll: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const WeeklyDetailScreen()),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: StatCard(
                      title: 'محفوظ',
                      value: ArabicNumbers.toArabicDigits(s.memorizedVerses),
                      suffix: ArabicNumbers.verseUnit(s.memorizedVerses),
                      description: s.inProgressVerses > 0
                          ? '+${ArabicNumbers.toArabicDigits(s.inProgressVerses)} قيد الحفظ'
                          : '${ArabicNumbers.formatPercentage(s.quranPercentage)} من القرآن',
                      art: Art.quran,
                      color: AppColors.primary,
                      progress: s.quranPercentage,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                      title: 'التتابع',
                      value: ArabicNumbers.toArabicDigits(s.currentStreak),
                      suffix: ArabicNumbers.dayUnit(s.currentStreak),
                      description: s.longestStreak > s.currentStreak
                          ? 'الأطول: ${ArabicNumbers.formatDayCount(s.longestStreak)}'
                          : 'استمر في العمل!',
                      art: Art.flame,
                      color: AppColors.amber,
                      progress: (s.currentStreak / 30).clamp(0.0, 1.0),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (stats.recentSessions.isEmpty)
              const EmptyActivityPlaceholder()
            else
              ActivityTimeline(
                sessions: stats.recentSessions.take(5).toList(),
                now: now,
                onViewAll: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ActivityDetailScreen()),
                ),
              ),
            const SizedBox(height: 8),
            AchievementRow(
              achievements: stats.achievements,
              onViewAll: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AchievementsScreen()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
