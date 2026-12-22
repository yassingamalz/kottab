import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/config/lane_styles.dart';
import 'package:kottab/models/daily_plan.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/date_formatter.dart';
import 'package:kottab/widgets/shared/circle_progress.dart';

/// Greeting, streak and the three lane rings — all driven by [plan].
class HeroSection extends StatelessWidget {
  final DailyPlan plan;
  final int streak;
  final double memorizedPercentage;
  final String userName;
  final DateTime today;

  const HeroSection({
    super.key,
    required this.plan,
    required this.streak,
    required this.memorizedPercentage,
    required this.today,
    this.userName = '',
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final greeting = userName.isEmpty ? 'مرحبًا بك' : 'مرحبًا $userName';

    return Container(
      width: double.infinity,
      color: colors.card,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(greeting, style: text.titleLarge, overflow: TextOverflow.ellipsis),
                    Text(
                      DateFormatter.formatArabicDate(today),
                      style: text.bodySmall?.copyWith(color: colors.textSecondary),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _StreakPill(streak: streak),
            ],
          ),
          const SizedBox(height: 20),
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: plan.progress),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => CircleProgress(
                progress: value,
                color: AppColors.primary,
                backgroundColor: colors.subtleFill,
                size: 150,
                strokeWidth: 14,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      ArabicNumbers.formatPercentage(value),
                      style: text.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      plan.isEmpty
                          ? 'لا مهام'
                          : '${ArabicNumbers.toArabicDigits(plan.doneTasks)} من ${ArabicNumbers.toArabicDigits(plan.totalTasks)} مهام',
                      style: text.bodySmall?.copyWith(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              for (final lane in SessionType.values)
                Expanded(child: _LaneSummary(plan: plan, lane: lane)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'محفوظ من القرآن: ${ArabicNumbers.formatPercentage(memorizedPercentage)}',
            style: text.bodySmall?.copyWith(color: colors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _StreakPill extends StatelessWidget {
  final int streak;
  const _StreakPill({required this.streak});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: colors.tint(AppColors.amber),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.local_fire_department, size: 16, color: context.kColors.ink(AppColors.amber)),
          const SizedBox(width: 4),
          Text(
            ArabicNumbers.formatDayCount(streak),
            style: Theme.of(context)
                .textTheme
                .labelMedium
                ?.copyWith(color: context.kColors.ink(AppColors.amber), fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _LaneSummary extends StatelessWidget {
  final DailyPlan plan;
  final SessionType lane;
  const _LaneSummary({required this.plan, required this.lane});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final tasks = plan.tasksFor(lane);
    final done = tasks.where((t) => t.done).length;
    final progress = tasks.isEmpty ? 0.0 : done / tasks.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleProgress(
          progress: progress,
          color: lane.color,
          backgroundColor: colors.subtleFill,
          size: 48,
          strokeWidth: 5,
          child: Icon(lane.icon, size: 18, color: context.kColors.ink(lane.color)),
        ),
        const SizedBox(height: 6),
        Text(
          tasks.isEmpty
              ? '—'
              : '${ArabicNumbers.toArabicDigits(done)}/${ArabicNumbers.toArabicDigits(tasks.length)}',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        Text(
          lane.label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.textSecondary),
        ),
      ],
    );
  }
}
