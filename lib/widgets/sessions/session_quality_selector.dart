import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/services/memorization_rules.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/haptics.dart';

/// Quality slider in 10 % steps with the engine's thresholds explained.
class SessionQualitySelector extends StatelessWidget {
  final double quality;
  final ValueChanged<double> onQualityChanged;

  const SessionQualitySelector({
    super.key,
    required this.quality,
    required this.onQualityChanged,
  });

  static Color colorFor(double q) {
    if (q >= MemorizationRules.goodQuality) return AppColors.primary;
    if (q >= MemorizationRules.failQuality) return AppColors.amber;
    return AppColors.danger;
  }

  static String descriptionFor(double q) {
    if (q >= 0.9) return 'ممتاز — حفظ متقن دون أخطاء';
    if (q >= MemorizationRules.goodQuality) return 'جيد — يُحتسب في التثبيت';
    if (q >= MemorizationRules.failQuality) return 'متوسط — لا يُحتسب ولا يُعيد العدّ';
    return 'ضعيف — يُعاد العدّ من البداية';
  }

  static IconData iconFor(double q) {
    if (q >= MemorizationRules.goodQuality) return Icons.sentiment_very_satisfied;
    if (q >= MemorizationRules.failQuality) return Icons.sentiment_neutral;
    return Icons.sentiment_dissatisfied;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final color = colorFor(quality);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('جودة الحفظ/المراجعة',
                  style: Theme.of(context).textTheme.titleMedium,
                  overflow: TextOverflow.ellipsis),
            ),
            Text(
              ArabicNumbers.formatPercentage(quality),
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: context.kColors.ink(color), fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 8,
            activeTrackColor: color,
            inactiveTrackColor: colors.subtleFill,
            thumbColor: color,
            overlayColor: color.withValues(alpha: 0.2),
          ),
          child: Slider(
            value: quality,
            min: 0.0,
            max: 1.0,
            divisions: 10,
            label: ArabicNumbers.formatPercentage(quality),
            onChanged: (v) {
              final stepped = (v * 10).round() / 10;
              if (stepped != quality) Haptics.selection();
              onQualityChanged(stepped);
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: colors.tint(color),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(iconFor(quality), color: colors.ink(color)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  descriptionFor(quality),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: context.kColors.ink(color)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
