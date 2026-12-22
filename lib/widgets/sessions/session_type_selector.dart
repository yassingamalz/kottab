import 'package:flutter/material.dart';
import 'package:kottab/utils/haptics.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/config/lane_styles.dart';
import 'package:kottab/models/session_type.dart';

/// Three-way lane picker. The engine's suggestion is marked; the user may
/// still pick another label (it only affects how the session is logged).
class SessionTypeSelector extends StatelessWidget {
  final SessionType selected;
  final SessionType suggested;
  final ValueChanged<SessionType> onSelected;

  const SessionTypeSelector({
    super.key,
    required this.selected,
    required this.suggested,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('نوع الجلسة', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        // All three chips take the height of the tallest, so a label that
        // wraps at a large font size does not misalign the row.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final type in SessionType.values) ...[
                Expanded(
                  child: _TypeOption(
                    type: type,
                    isSelected: selected == type,
                    isSuggested: suggested == type,
                    onTap: () {
                    if (type != selected) Haptics.selection();
                    onSelected(type);
                  },
                  ),
                ),
                if (type != SessionType.values.last) const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        if (selected != suggested) ...[
          const SizedBox(height: 8),
          Text(
            'اقتراح التطبيق لهذه المجموعة: ${suggested.label}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.textTertiary),
          ),
        ],
      ],
    );
  }
}

class _TypeOption extends StatelessWidget {
  final SessionType type;
  final bool isSelected;
  final bool isSuggested;
  final VoidCallback onTap;

  const _TypeOption({
    required this.type,
    required this.isSelected,
    required this.isSuggested,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final color = type.color;
    return Material(
      color: isSelected ? colors.tint(color) : colors.subtleFill,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? color : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(type.icon, color: isSelected ? colors.ink(color) : colors.textSecondary),
                  if (isSuggested)
                    Positioned(
                      top: -6,
                      left: -8,
                      child: Icon(Icons.auto_awesome, size: 12, color: context.kColors.ink(color)),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                type.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: isSelected ? colors.ink(color) : colors.textSecondary,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
