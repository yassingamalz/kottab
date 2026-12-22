import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/date_formatter.dart';

/// Card with a coloured title bar.
class StatsSection extends StatelessWidget {
  final String title;
  final Color color;
  final Widget child;

  const StatsSection({
    super.key,
    required this.title,
    required this.child,
    this.color = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: colors.tint(color),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(color: context.kColors.ink(color), fontWeight: FontWeight.bold),
            ),
          ),
          Padding(padding: const EdgeInsets.all(16), child: child),
        ],
      ),
    );
  }
}

/// Icon + label + value tile.
class MilestoneCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String value;

  const MilestoneCard({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: colors.subtleFill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: colors.tint(color), shape: BoxShape.circle),
            child: Icon(icon, color: context.kColors.ink(color), size: 20),
          ),
          const SizedBox(height: 8),
          Text(value,
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
          Text(title,
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: colors.textSecondary),
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

/// Label/value row with a divider.
class StatRow extends StatelessWidget {
  final String label;
  final String value;
  final bool last;

  const StatRow({super.key, required this.label, required this.value, this.last = false});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: colors.divider)),
      ),
      child: Row(
        children: [
          Expanded(child: Text(label, style: text.bodyMedium?.copyWith(color: colors.textSecondary))),
          const SizedBox(width: 8),
          Flexible(
            child: Text(value,
                style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                textAlign: TextAlign.left,
                overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}

/// Vertical bars per weekday (Saturday → Friday).
class WeeklyPattern extends StatelessWidget {
  /// Entries of [DateTime.weekday] → count, already ordered for display.
  final List<MapEntry<int, int>> data;
  final int maxValue;
  final Color color;

  const WeeklyPattern({
    super.key,
    required this.data,
    required this.maxValue,
    this.color = AppColors.secondary,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return SizedBox(
      height: 140,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final entry in data)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(ArabicNumbers.toArabicDigits(entry.value),
                        style: text.labelSmall?.copyWith(color: colors.textSecondary)),
                    const SizedBox(height: 4),
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: maxValue == 0 ? 0.02 : (entry.value / maxValue).clamp(0.02, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              color: entry.value == 0 ? colors.subtleFill : color,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(DateFormatter.getArabicDayShortName(entry.key),
                        style: text.labelSmall?.copyWith(color: colors.textSecondary)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
