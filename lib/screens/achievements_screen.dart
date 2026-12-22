import 'package:flutter/material.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/models/achievement.dart';
import 'package:kottab/providers/statistics_provider.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/date_formatter.dart';
import 'package:kottab/widgets/home/achievement_row.dart';
import 'package:kottab/widgets/shared/header_background.dart';
import 'package:kottab/widgets/shared/surface.dart';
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
        appBar: AppBar(flexibleSpace: const HeaderBackground(), title: const Text('الإنجازات')),
        body: HeaderScroll(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                margin: const EdgeInsets.only(bottom: 20),
                decoration: cardDecoration(context, radius: 24),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const ArtIcon(Art.trophy, size: 52),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'فتحت ${ArabicNumbers.toArabicDigits(unlocked.length)} من ${ArabicNumbers.formatAchievementCount(provider.achievements.length)}',
                            style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: provider.achievements.isEmpty ? 0 : unlocked.length / provider.achievements.length,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(3),
                      color: AppColors.primary,
                      backgroundColor: colors.track,
                    ),
                  ],
                ),
              ),
              _Section(title: 'الإنجازات المفتوحة', items: unlocked),
              _Section(title: 'الإنجازات القادمة', items: locked),
            ],
          ),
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
            padding: const EdgeInsets.all(14),
            decoration: cardDecoration(context),
            child: Row(
              children: [
                AchievementMedal(achievement: a),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 2),
                      Text(a.description, style: text.bodySmall?.copyWith(color: colors.textSecondary)),
                      if (a.isUnlocked) ...[
                        const SizedBox(height: 4),
                        Text(
                          'فُتح ${DateFormatter.formatArabicDateWithYear(a.unlockedAt!)}',
                          style: text.labelSmall?.copyWith(color: colors.ink(AppColors.primary)),
                        ),
                      ],
                    ],
                  ),
                ),
                if (!a.isUnlocked) ...[
                  const SizedBox(width: 8),
                  Text(ArabicNumbers.formatPercentage(a.progress), style: text.labelLarge),
                ],
              ],
            ),
          ),
        const SizedBox(height: 16),
      ],
    );
  }
}
