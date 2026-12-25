import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/widgets/shared/forward_chevron.dart';

/// A row of a card on the plan page and the station: icon, title, detail,
/// and what it opens or a control of its own.
class PlanTile extends StatelessWidget {
  final String art;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool last;

  const PlanTile({
    super.key,
    required this.art,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.trailing,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: colors.divider))),
          child: Row(
            children: [
              ArtIcon(art),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                    Text(subtitle, style: text.bodySmall?.copyWith(color: colors.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing ?? const ForwardChevron(),
            ],
          ),
        ),
      ),
    );
  }
}

/// «ثم تتابع من … سورة البقرة»: a label and its value.
class PlanLine extends StatelessWidget {
  final String label;
  final String value;

  const PlanLine(this.label, this.value, {super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 4, child: Text(label, style: text.bodyMedium)),
          const SizedBox(width: 8),
          Expanded(
            flex: 5,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: text.titleSmall
                  ?.copyWith(fontWeight: FontWeight.bold, color: context.kColors.ink(AppColors.primary)),
            ),
          ),
        ],
      ),
    );
  }
}
