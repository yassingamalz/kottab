import 'package:flutter/material.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/widgets/schedule/settings_item.dart';

/// The pace of new material: unit switch (ayat / rubʿ al-ḥizb), the
/// matching stepper and the memorization days. Used in the schedule tab
/// and in onboarding.
class PaceSettings extends StatelessWidget {
  final PaceUnit unit;
  final int dailyVerseTarget;
  final int rubPerDay;
  final Set<int> memorizationDays;
  final ValueChanged<PaceUnit> onUnitChanged;
  final ValueChanged<int> onDailyVerseTargetChanged;
  final ValueChanged<int> onRubPerDayChanged;
  final ValueChanged<Set<int>> onMemorizationDaysChanged;

  const PaceSettings({
    super.key,
    required this.unit,
    required this.dailyVerseTarget,
    required this.rubPerDay,
    required this.memorizationDays,
    required this.onUnitChanged,
    required this.onDailyVerseTargetChanged,
    required this.onRubPerDayChanged,
    required this.onMemorizationDaysChanged,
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
            title: 'آيات جديدة في اليوم',
            description: 'عدد الآيات الجديدة في كل يوم حفظ',
            value: dailyVerseTarget,
            minValue: AppSettings.minDailyVerseTarget,
            maxValue: AppSettings.maxDailyVerseTarget,
            onChanged: onDailyVerseTargetChanged,
          )
        else
          SettingsItem(
            title: 'أرباع الحزب في اليوم',
            description: 'ينتهي مقدار اليوم عند علامة الربع التالية في المصحف',
            value: rubPerDay,
            minValue: AppSettings.minRubPerDay,
            maxValue: AppSettings.maxRubPerDay,
            formatValue: AppSettings.rubLabel,
            onChanged: onRubPerDayChanged,
          ),
        SettingsWeekdays(
          title: 'أيام الحفظ الجديد',
          description: 'المراجعة كل يوم؛ الحفظ الجديد في الأيام المحددة فقط',
          value: memorizationDays,
          onChanged: onMemorizationDaysChanged,
        ),
      ],
    );
  }
}
