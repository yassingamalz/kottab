import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/models/daily_plan.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/services/memorization_rules.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/date_formatter.dart';
import 'package:kottab/widgets/home/today_focus.dart';

/// One day of the week plan. Today's tasks are tappable; future days are a
/// projection that assumes every task gets done.
class DaySchedule extends StatelessWidget {
  final DailyPlan plan;
  final bool isToday;
  final DateTime today;
  final ValueChanged<PlannedTask>? onTaskTap;

  const DaySchedule({
    super.key,
    required this.plan,
    required this.isToday,
    required this.today,
    this.onTaskTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final label = isToday
        ? 'اليوم'
        : MemorizationRules.daysBetween(today, plan.date) == 1
            ? 'غدًا'
            : DateFormatter.getArabicDayName(plan.date.weekday);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isToday ? AppColors.primary.withValues(alpha: 0.5) : colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isToday ? AppColors.fill(AppColors.primary) : colors.subtleFill,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    label,
                    style: text.labelLarge?.copyWith(
                      color: isToday ? Colors.white : colors.textPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    DateFormatter.formatArabicDate(plan.date),
                    style: text.bodySmall?.copyWith(color: colors.textSecondary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  plan.isEmpty
                      ? 'لا مهام'
                      : isToday
                          ? '${ArabicNumbers.toArabicDigits(plan.doneTasks)}/${ArabicNumbers.toArabicDigits(plan.totalTasks)}'
                          : ArabicNumbers.formatTaskCount(plan.totalTasks),
                  style: text.bodySmall?.copyWith(color: colors.textSecondary),
                ),
              ],
            ),
          ),
          if (plan.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Text('لا توجد مهام مجدولة لهذا اليوم',
                  style: text.bodyMedium?.copyWith(color: colors.textTertiary)),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                children: [
                  for (final lane in SessionType.values)
                    for (final task in plan.tasksFor(lane))
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: TaskCard(
                          task: task,
                          today: isToday ? today : null,
                          onTap: isToday && onTaskTap != null ? () => onTaskTap!(task) : null,
                        ),
                      ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
