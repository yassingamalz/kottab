import 'package:flutter/material.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/widgets/shared/surface.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/date_formatter.dart';

/// Card with a title.
class StatsSection extends StatelessWidget {
  final String title;
  final Widget child;

  const StatsSection({super.key, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: cardDecoration(context, radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Divider(),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// Icon + label + value tile.
class MilestoneCard extends StatelessWidget {
  final String art;
  final String title;
  final String value;

  const MilestoneCard({
    super.key,
    required this.art,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Column(
        children: [
          ArtIcon(art, size: 50),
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
      );
  }
}

/// Label/value row with a divider.
class StatRow extends StatelessWidget {
  final String label;
  final String value;
  final bool last;

  /// Small second line under the label.
  final String? note;

  const StatRow({super.key, required this.label, required this.value, this.last = false, this.note});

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
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: text.bodyMedium?.copyWith(color: colors.textSecondary)),
                if (note != null) Text(note!, style: text.labelSmall?.copyWith(color: colors.textTertiary)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(value,
                style: text.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.left),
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
