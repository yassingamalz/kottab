import 'package:flutter/material.dart';
import 'package:kottab/config/app_icons.dart';
import 'package:kottab/config/app_colors.dart';

/// The settings toggle. [label] is what screen readers announce, together
/// with the on/off state: pass the title of the row the switch belongs to.
class CustomSwitch extends StatelessWidget {
  /// Android's minimum touch target; the drawn switch is 48×28 inside it.
  static const double touchHeight = 48;

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String label;

  const CustomSwitch({super.key, required this.value, required this.onChanged, required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final enabled = onChanged != null;
    return MergeSemantics(
      child: Semantics(
        label: label,
        toggled: value,
        enabled: enabled,
        child: InkWell(
          onTap: enabled ? () => onChanged!(!value) : null,
          borderRadius: BorderRadius.circular(100),
          child: SizedBox(
            width: 48,
            height: touchHeight,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 48,
                height: 28,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(100),
                  color: enabled
                      ? (value ? AppColors.primary : colors.border)
                      : (value ? AppColors.primary.withValues(alpha: 0.5) : colors.border.withValues(alpha: 0.5)),
                ),
                child: AnimatedAlign(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOut,
                  alignment: value ? Alignment.centerLeft : Alignment.centerRight,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.card,
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1), blurRadius: 2, offset: const Offset(0, 1)),
                      ],
                    ),
                    child: value ? Icon(AppIcons.check, size: 14, color: context.kColors.ink(AppColors.primary)) : null,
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
