import 'package:flutter/material.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/widgets/schedule/settings_item.dart';

/// The pace of new material: unit switch (ayat / rubʿ al-ḥizb), the
/// matching stepper and the memorization days. Used in the schedule tab
/// and in onboarding.
class PaceSettings extends StatelessWidget {
  final PaceUnit unit;
  final int dailyVerseTarget;
  /// What [dailyVerseTarget] really gives on an average day (sets are not
  /// split), see `Scheduler.realDailyVerses`.
  final int realDailyVerses;
  final int rubPerDay;
  final Set<int> memorizationDays;
  final ValueChanged<PaceUnit> onUnitChanged;
  final ValueChanged<int> onDailyVerseTargetChanged;
  final ValueChanged<int> onRubPerDayChanged;
  final ValueChanged<Set<int>> onMemorizationDaysChanged;

  /// Without the explanations, to fit the first-run page on one screen.
  final bool compact;

  const PaceSettings({
    super.key,
    required this.unit,
    required this.dailyVerseTarget,
    required this.realDailyVerses,
    required this.rubPerDay,
    required this.memorizationDays,
    required this.onUnitChanged,
    required this.onDailyVerseTargetChanged,
    required this.onRubPerDayChanged,
    required this.onMemorizationDaysChanged,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SettingsChoice<PaceUnit>(
          title: 'مقدار الحفظ الجديد',
          description: compact ? null : 'بعدد الآيات، أو بأرباع الحزب حسب علامات المصحف',
          value: unit,
          options: {for (final u in PaceUnit.values) u: u.label},
          onChanged: onUnitChanged,
        ),
        if (unit == PaceUnit.ayat)
          SettingsItem(
            title: 'آيات جديدة في اليوم',
            description: compact ? null : 'عدد الآيات الجديدة في كل يوم حفظ',
            value: dailyVerseTarget,
            minValue: AppSettings.minDailyVerseTarget,
            maxValue: AppSettings.maxDailyVerseTarget,
            note: realDailyVerses == 0 || realDailyVerses == dailyVerseTarget
                ? null
                : 'فعليًا نحو ${ArabicNumbers.formatVerseCount(realDailyVerses)} في اليوم، لأن المجموعات لا تُجزّأ',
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
          description: compact ? 'المراجعة كل يوم' : 'المراجعة كل يوم؛ الحفظ الجديد في الأيام المحددة فقط',
          value: memorizationDays,
          onChanged: onMemorizationDaysChanged,
        ),
      ],
    );
  }
}
