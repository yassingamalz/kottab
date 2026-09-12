import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/schedule_provider.dart';
import 'package:kottab/widgets/schedule/day_schedule.dart';
import 'package:kottab/widgets/schedule/pace_settings.dart';
import 'package:kottab/widgets/schedule/settings_item.dart';
import 'package:kottab/widgets/sessions/session_modal_launcher.dart';
import 'package:provider/provider.dart';

/// 7-day plan (today + projection) and the algorithm settings.
class ScheduleScreen extends StatelessWidget {
  const ScheduleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ScheduleProvider>();
    final today = context.read<AppStore>().now;
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;

    if (provider.isLoading) return const Center(child: CircularProgressIndicator());

    return Directionality(
      textDirection: TextDirection.rtl,
      child: RefreshIndicator(
        onRefresh: () async => provider.refresh(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            for (var i = 0; i < provider.weekPlan.length; i++)
              DaySchedule(
                plan: provider.weekPlan[i],
                isToday: i == 0,
                today: today,
                onTaskTap: (task) => startSessionForTask(context, task),
              ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                    child: Row(
                      children: [
                        const Icon(Icons.tune, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text('إعدادات الخوارزمية',
                              style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ),
                  PaceSettings(
                    unit: provider.paceUnit,
                    dailyVerseTarget: provider.dailyVerseTarget,
                    rubPerDay: provider.rubPerDay,
                    onUnitChanged: provider.setPaceUnit,
                    onDailyVerseTargetChanged: provider.setDailyVerseTarget,
                    onRubPerDayChanged: provider.setRubPerDay,
                  ),
                  SettingsItem(
                    title: 'حجم مجموعة المراجعة',
                    description: 'آخر كم آية محفوظة تُراجع يوميًا',
                    value: provider.reviewWindowVerses,
                    minValue: AppSettings.minReviewWindowVerses,
                    maxValue: AppSettings.maxReviewWindowVerses,
                    onChanged: provider.setReviewWindowVerses,
                  ),
                  SettingsItem(
                    title: 'دورة المجموعة القديمة',
                    description: 'أيام بين مراجعات المحفوظ القديم',
                    value: provider.oldReviewCycleDays,
                    minValue: AppSettings.minOldReviewCycleDays,
                    maxValue: AppSettings.maxOldReviewCycleDays,
                    onChanged: provider.setOldReviewCycleDays,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.tint(AppColors.secondary),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('كيف يعمل الجدول؟',
                      style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: AppColors.secondary)),
                  const SizedBox(height: 8),
                  Text(
                    '• حفظ جديد: مجموعات جديدة بترتيب المصحف بقدر الهدف اليومي.\n'
                    '• مراجعة قريبة: آخر ما حفظته (بحجم مجموعة المراجعة) يُراجَع كل يوم.\n'
                    '• مراجعة بعيدة: ما خرج من نافذة المراجعة يعود وفق التكرار المتباعد؛ '
                    'تبدأ الفترة بدورة المجموعة القديمة وتطول كلما كانت جودة المراجعة أعلى.\n'
                    '• تُعدّ المجموعة محفوظة بعد ثلاث مراجعات جيدة متتالية (٧٠٪ فأكثر).',
                    style: text.bodySmall?.copyWith(color: colors.textSecondary, height: 1.6),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
