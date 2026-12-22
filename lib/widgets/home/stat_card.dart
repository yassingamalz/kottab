import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';

/// Small KPI tile with an icon, a value, a caption and a thin progress bar.
class StatCard extends StatelessWidget {
  final String title;
  final String value;
  final String suffix;
  final String description;
  final IconData icon;
  final Color color;
  final double progress;

  const StatCard({
    super.key,
    required this.title,
    required this.value,
    required this.suffix,
    required this.description,
    required this.icon,
    required this.color,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(color: colors.tint(color), shape: BoxShape.circle),
                child: Icon(icon, size: 18, color: context.kColors.ink(color)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    style: text.bodyMedium?.copyWith(color: colors.textSecondary),
                    overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          const SizedBox(height: 10),
          RichText(
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            text: TextSpan(
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary),
              children: [
                TextSpan(text: value),
                TextSpan(text: ' $suffix', style: text.bodyMedium?.copyWith(color: colors.textSecondary)),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(description,
              style: text.bodySmall?.copyWith(color: colors.textTertiary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: colors.subtleFill,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ],
      ),
    );
  }
}
