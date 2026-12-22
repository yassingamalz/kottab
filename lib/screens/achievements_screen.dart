import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/models/achievement.dart';
import 'package:kottab/providers/statistics_provider.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/date_formatter.dart';
import 'package:kottab/widgets/home/achievement_row.dart';
import 'package:provider/provider.dart';

class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StatisticsProvider>();
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final unlocked = provider.unlockedAchievements
      ..sort((a, b) => b.unlockedAt!.compareTo(a.unlockedAt!));
    final locked = provider.lockedAchievements
      ..sort((a, b) => b.progress.compareTo(a.progress));

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('الإنجازات')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: colors.tint(AppColors.amber),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(Icons.emoji_events, color: context.kColors.ink(AppColors.amber), size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'فتحت ${ArabicNumbers.toArabicDigits(unlocked.length)} من ${ArabicNumbers.formatAchievementCount(provider.achievements.length)}',
                      style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
            _Section(title: 'الإنجازات المفتوحة', items: unlocked),
            _Section(title: 'الإنجازات القادمة', items: locked),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final List<Achievement> items;
  const _Section({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        for (final a in items)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: a.isUnlocked ? AppColors.amber.withValues(alpha: 0.5) : colors.border,
              ),
            ),
            child: Row(
              children: [
                AchievementBadge(achievement: a, size: 52),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(a.description, style: text.bodySmall?.copyWith(color: colors.textSecondary)),
                      const SizedBox(height: 4),
                      Text(
                        a.isUnlocked
                            ? 'فُتح ${DateFormatter.formatArabicDateWithYear(a.unlockedAt!)}'
                            : 'التقدم: ${ArabicNumbers.formatPercentage(a.progress)}',
                        style: text.labelSmall?.copyWith(
                          color: a.isUnlocked ? colors.ink(AppColors.amber) : colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),
      ],
    );
  }
}
