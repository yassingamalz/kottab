import 'package:flutter/material.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/schedule_provider.dart';
import 'package:kottab/screens/plan/plan_screen.dart';
import 'package:kottab/widgets/plan/plan_widgets.dart';
import 'package:kottab/widgets/schedule/day_schedule.dart';
import 'package:kottab/widgets/sessions/session_modal_launcher.dart';
import 'package:kottab/widgets/shared/surface.dart';
import 'package:provider/provider.dart';

/// 7-day plan (today + projection), with the way to the plan's settings.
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
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              decoration: cardDecoration(context),
              child: PlanTile(
                art: Art.gauge,
                title: 'خطة الحفظ',
                subtitle: '${provider.settings.paceLabel} · ${provider.settings.newOrder.label}',
                onTap: () => PlanScreen.open(context),
                last: true,
              ),
            ),
            for (var i = 0; i < provider.weekPlan.length; i++)
              DaySchedule(
                plan: provider.weekPlan[i],
                isToday: i == 0,
                today: today,
                onTaskTap: (task) => startSessionForTask(context, task),
              ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.tint(AppColors.secondary),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('كيف يعمل الجدول؟',
                      style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: context.kColors.ink(AppColors.secondary))),
                  const SizedBox(height: 8),
                  Text(
                    '• حفظ جديد: مقدار اليوم بالترتيب الذي تختاره، في أيام الحفظ التي تختارها.\n'
                    '• مراجعة قريبة: آخر ما حفظته (بحجم مجموعة المراجعة) يُراجَع كل يوم.\n'
                    '• مراجعة بعيدة: ما خرج من نافذة المراجعة يعود وفق التكرار المتباعد؛ '
                    'تبدأ الفترة بدورة المجموعة القديمة وتطول كلما كانت جودة المراجعة أعلى.\n'
                    '• المجموعات المتتالية من السورة نفسها تُعرض مهمةً واحدة وتُسجَّل بجلسة واحدة؛ '
                    'ومع الحفظ بأرباع الحزب تقف المهام عند علامات الأرباع.\n'
                    '• تُعدّ المجموعة محفوظة بعد ثلاث مراجعات جيدة متتالية (٧٠٪ فأكثر) في أيام مختلفة؛ '
                    'وتكرار المراجعة في اليوم نفسه يُحسب بربع مراجعة.\n'
                    '• بعد انقطاع عن المراجعة تُوزَّع المراجعات المتأخرة على الأيام التالية، الأقدم أولًا.',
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
