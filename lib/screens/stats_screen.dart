import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/models/statistics_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/statistics_provider.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/date_formatter.dart';
import 'package:kottab/widgets/shared/circle_progress.dart';
import 'package:kottab/widgets/stats/stats_widgets.dart';
import 'package:provider/provider.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StatisticsProvider>();
    final now = context.read<AppStore>().now;
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final s = provider.statistics;

    if (provider.isLoading) return const Center(child: CircularProgressIndicator());

    return Directionality(
      textDirection: TextDirection.rtl,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          StatsSection(
            title: 'نظرة عامة على التقدم',
            child: Column(
              children: [
                CircleProgress(
                  progress: s.quranPercentage,
                  color: AppColors.primary,
                  backgroundColor: colors.subtleFill,
                  size: 180,
                  strokeWidth: 16,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(ArabicNumbers.formatPercentage(s.quranPercentage),
                          style: text.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
                      Text('من القرآن', style: text.bodySmall?.copyWith(color: colors.textSecondary)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                StatRow(
                  label: 'آيات محفوظة',
                  value: '${ArabicNumbers.toArabicDigits(s.memorizedVerses)} / ${ArabicNumbers.toArabicDigits(Statistics.quranVerseCount)}',
                ),
                StatRow(label: 'آيات قيد الحفظ', value: ArabicNumbers.toArabicDigits(s.inProgressVerses)),
                StatRow(label: 'سور مكتملة', value: ArabicNumbers.toArabicDigits(s.memorizedSurahs), last: true),
              ],
            ),
          ),
          StatsSection(
            title: 'الاستمرارية',
            color: AppColors.amber,
            child: Row(
              children: [
                Expanded(
                  child: MilestoneCard(
                    icon: Icons.local_fire_department,
                    color: AppColors.amber,
                    title: 'التتابع الحالي',
                    value: ArabicNumbers.formatDayCount(s.currentStreak),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: MilestoneCard(
                    icon: Icons.emoji_events,
                    color: AppColors.purple,
                    title: 'أطول تتابع',
                    value: ArabicNumbers.formatDayCount(s.longestStreak),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: MilestoneCard(
                    icon: Icons.calendar_month,
                    color: AppColors.blue,
                    title: 'أيام النشاط',
                    value: ArabicNumbers.formatDayCount(s.daysActive),
                  ),
                ),
              ],
            ),
          ),
          StatsSection(
            title: 'إحصائيات المراجعة',
            color: AppColors.secondary,
            child: Column(
              children: [
                StatRow(label: 'إجمالي الجلسات', value: ArabicNumbers.toArabicDigits(s.totalSessions)),
                StatRow(label: 'جلسات المراجعة', value: ArabicNumbers.toArabicDigits(s.totalReviews)),
                StatRow(label: 'متوسط الجودة', value: ArabicNumbers.formatPercentage(s.averageQuality)),
                StatRow(
                  label: 'الأكثر مراجعة',
                  value: s.mostReviewedSetLabel.isEmpty
                      ? '—'
                      : '${ArabicNumbers.convertDigits(s.mostReviewedSetLabel)} (${ArabicNumbers.toArabicDigits(s.mostReviewedSetCount)})',
                ),
                StatRow(
                  label: 'آخر نشاط',
                  value: s.lastActivity == null ? '—' : DateFormatter.getRelativeDateString(s.lastActivity!, now: now),
                  last: true,
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text('الجلسات حسب اليوم', style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 8),
                WeeklyPattern(data: provider.weeklyPattern, maxValue: provider.maxDailySessions),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
