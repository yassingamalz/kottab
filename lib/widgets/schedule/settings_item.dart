import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/haptics.dart';

/// Labelled integer stepper used for the algorithm settings.
class SettingsItem extends StatelessWidget {
  final String title;
  final String description;
  final int value;
  final int minValue;
  final int maxValue;
  final ValueChanged<int> onChanged;

  /// Shows a word instead of the number («ربع», «نصف» …); the value box
  /// grows to fit it.
  final String Function(int value)? formatValue;

  const SettingsItem({
    super.key,
    required this.title,
    required this.description,
    required this.value,
    required this.onChanged,
    this.minValue = 1,
    this.maxValue = 50,
    this.formatValue,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.divider))),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(description, style: text.bodySmall?.copyWith(color: colors.textSecondary)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _StepButton(
            icon: Icons.remove,
            enabled: value > minValue,
            onTap: () => onChanged(value - 1),
          ),
          Container(
            width: formatValue == null ? 44 : null,
            height: 36,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            padding: formatValue == null ? null : const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: colors.subtleFill,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: colors.border),
            ),
            child: Center(
              child: Text(
                formatValue?.call(value) ?? ArabicNumbers.toArabicDigits(value),
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          _StepButton(
            icon: Icons.add,
            enabled: value < maxValue,
            primary: true,
            onTap: () => onChanged(value + 1),
          ),
        ],
      ),
    );
  }
}

/// Labelled segmented choice used for the algorithm settings.
class SettingsChoice<T> extends StatelessWidget {
  final String title;
  final String description;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  const SettingsChoice({
    super.key,
    required this.title,
    required this.description,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.divider))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(description, style: text.bodySmall?.copyWith(color: colors.textSecondary)),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<T>(
              segments: [
                for (final entry in options.entries)
                  ButtonSegment<T>(value: entry.key, label: Text(entry.value)),
              ],
              selected: {value},
              showSelectedIcon: false,
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                textStyle: WidgetStatePropertyAll(text.labelLarge),
              ),
              onSelectionChanged: (s) {
                if (s.first != value) Haptics.selection();
                onChanged(s.first);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final bool primary;
  final VoidCallback onTap;

  const _StepButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
    this.primary = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final bg = !enabled
        ? colors.subtleFill
        : primary
            ? AppColors.primary
            : colors.subtleFill;
    final fg = !enabled
        ? colors.textTertiary
        : primary
            ? Colors.white
            : colors.textSecondary;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: enabled ? onTap : null,
        child: SizedBox(width: 36, height: 36, child: Icon(icon, size: 18, color: fg)),
      ),
    );
  }
}
