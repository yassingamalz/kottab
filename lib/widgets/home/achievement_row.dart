import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/models/achievement.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/widgets/shared/circle_progress.dart';
import 'package:kottab/widgets/shared/see_all_button.dart';

/// Horizontal strip: unlocked achievements first, then the closest locked ones.
class AchievementRow extends StatelessWidget {
  final List<Achievement> achievements;
  final VoidCallback? onViewAll;

  const AchievementRow({super.key, required this.achievements, this.onViewAll});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final sorted = [...achievements]
      ..sort((a, b) {
        if (a.isUnlocked != b.isUnlocked) return a.isUnlocked ? -1 : 1;
        return b.progress.compareTo(a.progress);
      });
    final shown = sorted.take(6).toList();
    return Container(
      width: double.infinity,
      color: colors.card,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'الإنجازات',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold, fontSize: 18),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SeeAllButton(onPressed: onViewAll),
            ],
          ),
          const SizedBox(height: 12),
          // A plain row takes the height of its tallest badge, so two-line
          // titles and larger system font sizes never overflow a fixed height.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < shown.length; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  AchievementBadge(achievement: shown[i]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Icon in a ring showing progress toward the achievement.
class AchievementBadge extends StatelessWidget {
  final Achievement achievement;
  final double size;

  const AchievementBadge({super.key, required this.achievement, this.size = 56});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final unlocked = achievement.isUnlocked;
    final color = unlocked ? AppColors.amber : colors.textTertiary;
    return SizedBox(
      width: 84,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleProgress(
            progress: achievement.progress,
            color: color,
            backgroundColor: colors.subtleFill,
            size: size,
            strokeWidth: 4,
            child: Icon(achievement.icon, color: context.kColors.ink(color), size: size * 0.4),
          ),
          const SizedBox(height: 6),
          Text(
            achievement.title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: unlocked ? colors.textPrimary : colors.textSecondary,
                  fontWeight: unlocked ? FontWeight.w600 : FontWeight.normal,
                ),
          ),
          if (!unlocked)
            Text(
              ArabicNumbers.formatPercentage(achievement.progress),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: colors.textTertiary),
            ),
        ],
      ),
    );
  }
}
