import 'package:flutter/material.dart';
import 'package:kottab/config/app_icons.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/models/user_model.dart';
import 'package:kottab/utils/date_formatter.dart';
import 'package:kottab/widgets/shared/circle_progress.dart';
import 'package:kottab/widgets/shared/see_all_button.dart';
import 'package:kottab/widgets/shared/surface.dart';

/// Seven small rings — one per day, oldest first, today last.
class WeeklyProgress extends StatelessWidget {
  final List<DailyProgress> days;
  final DateTime today;
  final VoidCallback? onViewAll;

  const WeeklyProgress({
    super.key,
    required this.days,
    required this.today,
    this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle('تقدم الأسبوع', trailing: SeeAllButton(onPressed: onViewAll)),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final day in days) Expanded(child: _DayRing(day: day, today: today)),
              // The + button floats over this end of the row.
              const SizedBox(width: 60),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayRing extends StatelessWidget {
  final DailyProgress day;
  final DateTime today;
  const _DayRing({required this.day, required this.today});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final isToday = day.date.year == today.year &&
        day.date.month == today.month &&
        day.date.day == today.day;
    final hasActivity = day.tasksTotal > 0 || day.versesCovered > 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleProgress(
          progress: day.progress,
          color: isToday ? AppColors.primary : AppColors.secondary,
          backgroundColor: colors.track,
          size: 34,
          strokeWidth: 3,
          child: hasActivity && day.progress >= 1.0
              ? Icon(AppIcons.check, size: 16, color: colors.ink(isToday ? AppColors.primary : AppColors.secondary))
              : null,
        ),
        const SizedBox(height: 6),
        Text(
          DateFormatter.getArabicDayShortName(day.date.weekday),
          style: TextStyle(
            fontSize: 13,
            fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
            color: isToday ? colors.ink(AppColors.primary) : colors.textSecondary,
          ),
        ),
      ],
    );
  }
}
