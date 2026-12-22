import 'package:flutter/material.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/config/app_icons.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/config/lane_styles.dart';
import 'package:kottab/models/daily_plan.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/date_formatter.dart';
import 'package:kottab/widgets/shared/circle_progress.dart';
import 'package:kottab/widgets/shared/header_background.dart';
import 'package:kottab/widgets/shared/surface.dart';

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

    return Stack(
      children: [
        // The emerald goes on behind the upper part of the card.
        Positioned.fill(
          bottom: 120,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
            child: HeaderBackground(offset: HeaderBackground.belowAppBar(context)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          greeting,
                          style: text.titleLarge?.copyWith(color: AppColors.onHeader, fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          DateFormatter.formatArabicDate(today),
                          style: text.bodySmall?.copyWith(color: AppColors.onHeaderSoft),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _StreakPill(streak: streak),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                decoration: cardDecoration(context, radius: 24),
                padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const SizedBox(width: 4),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: plan.progress),
                          duration: const Duration(milliseconds: 900),
                          curve: Curves.easeOutCubic,
                          builder: (context, value, _) => CircleProgress(
                            progress: value,
                            color: AppColors.primary,
                            backgroundColor: colors.track,
                            size: 112,
                            strokeWidth: 9,
                            child: Text(
                              ArabicNumbers.formatPercentage(value),
                              style: text.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                plan.isEmpty
                                    ? 'لا مهام اليوم'
                                    : '${ArabicNumbers.toArabicDigits(plan.doneTasks)} من ${ArabicNumbers.formatTaskCount(plan.totalTasks, genitive: true)}',
                                style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'محفوظ من القرآن: ${ArabicNumbers.formatPercentage(memorizedPercentage)}',
                                style: text.bodySmall?.copyWith(color: colors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Divider(),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final lane in SessionType.values)
                          Expanded(child: _LaneSummary(plan: plan, lane: lane)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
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
        // Opaque: it lies on the emerald.
        color: Color.alphaBlend(colors.tint(AppColors.amber), colors.card),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppIcons.flame, size: 16, color: context.kColors.ink(AppColors.amber)),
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
          backgroundColor: Colors.transparent,
          size: 58,
          strokeWidth: 2.5,
          child: ArtIcon(lane.art, size: 48),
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
