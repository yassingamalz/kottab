import 'package:flutter/material.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/widgets/schedule/settings_item.dart';

/// The daily pace: unit switch (ayat / rubʿ al-ḥizb) and the matching
/// stepper. Used in the schedule tab and in onboarding.
class PaceSettings extends StatelessWidget {
  final PaceUnit unit;
  final int dailyVerseTarget;
  final int rubPerDay;
  final ValueChanged<PaceUnit> onUnitChanged;
  final ValueChanged<int> onDailyVerseTargetChanged;
  final ValueChanged<int> onRubPerDayChanged;

  const PaceSettings({
    super.key,
    required this.unit,
    required this.dailyVerseTarget,
    required this.rubPerDay,
    required this.onUnitChanged,
    required this.onDailyVerseTargetChanged,
    required this.onRubPerDayChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SettingsChoice<PaceUnit>(
          title: 'مقدار الحفظ الجديد',
          description: 'بعدد الآيات، أو بأرباع الحزب حسب علامات المصحف',
          value: unit,
          options: {for (final u in PaceUnit.values) u: u.label},
          onChanged: onUnitChanged,
        ),
        if (unit == PaceUnit.ayat)
          SettingsItem(
            title: 'آيات جديدة يوميًا',
            description: 'عدد الآيات الجديدة للحفظ كل يوم',
            value: dailyVerseTarget,
            minValue: AppSettings.minDailyVerseTarget,
            maxValue: AppSettings.maxDailyVerseTarget,
            onChanged: onDailyVerseTargetChanged,
          )
        else
          SettingsItem(
            title: 'أرباع الحزب يوميًا',
            description: 'ينتهي مقدار اليوم عند علامة الربع التالية، بمجموعات كاملة',
            value: rubPerDay,
            minValue: AppSettings.minRubPerDay,
            maxValue: AppSettings.maxRubPerDay,
            formatValue: AppSettings.rubLabel,
            onChanged: onRubPerDayChanged,
          ),
      ],
    );
  }
}
