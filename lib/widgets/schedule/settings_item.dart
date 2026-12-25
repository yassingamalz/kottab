import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/date_formatter.dart';
import 'package:kottab/utils/haptics.dart';

/// Labelled integer stepper used for the algorithm settings.
class SettingsItem extends StatelessWidget {
  final String title;
  final String? description;
  final int value;
  final int minValue;
  final int maxValue;
  final ValueChanged<int> onChanged;

  /// An extra line that stands out from the description.
  final String? note;

  /// Shows a word instead of the number («ربع», «نصف» …); the value box
  /// grows to fit it.
  final String Function(int value)? formatValue;

  const SettingsItem({
    super.key,
    required this.title,
    this.description,
    required this.value,
    required this.onChanged,
    this.minValue = 1,
    this.maxValue = 50,
    this.formatValue,
    this.note,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.divider))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                    if (description != null)
                      Text(description!, style: text.bodySmall?.copyWith(color: colors.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _StepButton(
                icon: Icons.remove,
                enabled: value > minValue,
                onTap: () => onChanged(value - 1),
              ),
              Container(
                width: formatValue == null ? 44 : null,
                height: 36,
                margin: const EdgeInsets.symmetric(horizontal: 4),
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
          if (note != null) ...[
            const SizedBox(height: 6),
            Text(
              note!,
              style: text.bodySmall?.copyWith(color: colors.ink(AppColors.amber), fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }
}

/// The segmented choices of the settings: the selected half is filled.
ButtonStyle segmentedStyle(BuildContext context) {
  final colors = context.kColors;
  bool on(Set<WidgetState> states) => states.contains(WidgetState.selected);
  return ButtonStyle(
    visualDensity: VisualDensity.compact,
    textStyle: WidgetStatePropertyAll(Theme.of(context).textTheme.labelLarge),
    side: WidgetStatePropertyAll(BorderSide(color: colors.border)),
    backgroundColor: WidgetStateProperty.resolveWith((s) => on(s) ? AppColors.fill(AppColors.primary) : colors.card),
    foregroundColor: WidgetStateProperty.resolveWith((s) => on(s) ? Colors.white : colors.textPrimary),
  );
}

/// Labelled segmented choice used for the algorithm settings.
class SettingsChoice<T> extends StatelessWidget {
  final String title;
  final String? description;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  const SettingsChoice({
    super.key,
    required this.title,
    this.description,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.divider))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
          if (description != null)
            Text(description!, style: text.bodySmall?.copyWith(color: colors.textSecondary)),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<T>(
              segments: [
                for (final entry in options.entries)
                  ButtonSegment<T>(value: entry.key, label: Text(entry.value)),
              ],
              selected: {value},
              showSelectedIcon: false,
              style: segmentedStyle(context),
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

/// Labelled weekday toggles (Saturday first) used for the memorization days.
class SettingsWeekdays extends StatelessWidget {
  final String title;
  final String? description;
  final Set<int> value;
  final ValueChanged<Set<int>> onChanged;

  const SettingsWeekdays({
    super.key,
    required this.title,
    this.description,
    required this.value,
    required this.onChanged,
  });

  /// «كل يوم» / «٣ أيام: السبت، الاثنين، الأربعاء» / «مراجعة فقط، بلا حفظ جديد».
  static String summary(Set<int> days) {
    if (days.isEmpty) return 'مراجعة فقط، بلا حفظ جديد';
    if (days.length == AppSettings.allWeekdays.length) return 'كل يوم';
    final names = [
      for (final d in AppSettings.weekOrder)
        if (days.contains(d)) DateFormatter.getArabicDayName(d),
    ];
    return '${ArabicNumbers.formatDayCount(days.length)}: ${names.join('، ')}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.divider))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
          if (description != null)
            Text(description!, style: text.bodySmall?.copyWith(color: colors.textSecondary)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final day in AppSettings.weekOrder)
                // A narrow screen makes them smaller instead of cutting one off.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _DayToggle(
                      weekday: day,
                      selected: value.contains(day),
                      onTap: () {
                        Haptics.selection();
                        final next = Set<int>.from(value);
                        if (!next.remove(day)) next.add(day);
                        onChanged(next);
                      },
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            summary(value),
            style: text.bodySmall?.copyWith(color: context.kColors.ink(AppColors.primary), fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _DayToggle extends StatelessWidget {
  final int weekday;
  final bool selected;
  final VoidCallback onTap;

  const _DayToggle({required this.weekday, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final name = DateFormatter.getArabicDayName(weekday);
    return Semantics(
      label: name,
      toggled: selected,
      button: true,
      child: Tooltip(
        message: name,
        child: Material(
          color: selected ? AppColors.fill(AppColors.primary) : colors.subtleFill,
          shape: CircleBorder(side: BorderSide(color: selected ? AppColors.primary : colors.border)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 40,
              height: 40,
              child: Center(
                child: Text(
                  DateFormatter.getArabicDayShortName(weekday),
                  style: text.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : colors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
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
            ? AppColors.fill(AppColors.primary)
            : colors.subtleFill;
    final fg = !enabled
        ? colors.textTertiary
        : primary
            ? Colors.white
            : colors.textSecondary;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: enabled ? onTap : null,
        child: SizedBox(width: 48, height: 48, child: Icon(icon, size: 20, color: fg)),
      ),
    );
  }
}
