import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/models/user_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/statistics_provider.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/date_formatter.dart';
import 'package:kottab/widgets/shared/circle_progress.dart';
import 'package:kottab/widgets/stats/stats_widgets.dart';
import 'package:provider/provider.dart';

/// Day-by-day completion for the last two weeks.
class WeeklyDetailScreen extends StatelessWidget {
  const WeeklyDetailScreen({super.key});

  /// "لا نشاط" for a day with nothing planned, "٠ من ٣ مهام · لم تُسجَّل جلسة"
  /// for a skipped day, else tasks done and ayat covered.
  static String _describe(DailyProgress day) {
    if (day.tasksTotal == 0 && day.versesCovered == 0) return 'لا نشاط';
    final tasks =
        '${ArabicNumbers.toArabicDigits(day.tasksDone)} من ${ArabicNumbers.toArabicDigits(day.tasksTotal)} مهام';
    if (day.versesCovered == 0) return '$tasks · لم تُسجَّل جلسة';
    return '$tasks · ${ArabicNumbers.formatVerseCount(day.versesCovered)}';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StatisticsProvider>();
    final now = context.read<AppStore>().now;
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final days = provider.lastDays(14).reversed.toList();
    final week = provider.lastDays(7);
    final weekVerses = week.fold<int>(0, (s, d) => s + d.versesCovered);
    final weekDone = week.fold<int>(0, (s, d) => s + d.tasksDone);
    final weekTotal = week.fold<int>(0, (s, d) => s + d.tasksTotal);
    final activeDays = week.where((d) => d.versesCovered > 0).length;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('تقدم الأسبوع')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            StatsSection(
              title: 'ملخص آخر ٧ أيام',
              // IntrinsicHeight + stretch: the three tiles share the height of
              // the tallest one even when only some titles wrap to two lines.
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: MilestoneCard(
                        icon: Icons.menu_book,
                        color: AppColors.primary,
                        title: 'آيات تمت تلاوتها',
                        value: ArabicNumbers.toArabicDigits(weekVerses),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: MilestoneCard(
                        icon: Icons.task_alt,
                        color: AppColors.secondary,
                        title: 'مهام مكتملة',
                        value:
                            '${ArabicNumbers.toArabicDigits(weekDone)}/${ArabicNumbers.toArabicDigits(weekTotal)}',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: MilestoneCard(
                        icon: Icons.calendar_today,
                        color: AppColors.amber,
                        title: 'أيام نشطة',
                        value: '${ArabicNumbers.toArabicDigits(activeDays)}/٧',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            StatsSection(
              title: 'آخر ١٤ يومًا',
              color: AppColors.secondary,
              child: Column(
                children: [
                  for (var i = 0; i < days.length; i++)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        border: i == days.length - 1
                            ? null
                            : Border(bottom: BorderSide(color: colors.divider)),
                      ),
                      child: Row(
                        children: [
                          CircleProgress(
                            progress: days[i].progress,
                            color: days[i].progress >= 1 ? AppColors.primary : AppColors.secondary,
                            backgroundColor: colors.subtleFill,
                            size: 36,
                            strokeWidth: 4,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  i == 0 ? 'اليوم' : DateFormatter.formatArabicDate(days[i].date),
                                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  _describe(days[i]),
                                  style: text.bodySmall?.copyWith(color: colors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            ArabicNumbers.formatPercentage(days[i].progress),
                            style: text.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Text(
              'آخر تحديث: ${DateFormatter.formatArabicDate(now)}',
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: colors.textTertiary),
            ),
          ],
        ),
      ),
    );
  }
}
