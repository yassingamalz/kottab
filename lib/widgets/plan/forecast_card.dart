import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/services/forecast_service.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/widgets/plan/plan_widgets.dart';
import 'package:kottab/widgets/shared/surface.dart';
import 'package:provider/provider.dart';

/// «سورة البقرة … نحو ٤ أسابيع»: the goal at hand and the whole Quran.
/// [daysFor] is one of the two estimates.
class ForecastLines extends StatelessWidget {
  final int? Function(ForecastGoal goal) daysFor;

  const ForecastLines({super.key, required this.daysFor});

  @override
  Widget build(BuildContext context) {
    final goal = context.watch<AppStore>().currentGoal;
    return Column(
      children: [
        for (final g in [if (goal != null) goal, ForecastGoal.quran])
          if (daysFor(g) case final days?) PlanLine(g.label, ArabicNumbers.formatEstimate(days)),
      ],
    );
  }
}

/// Why there is no forecast, when there is none.
String? noForecastReason(AppStore store) {
  if (store.nextNewSet() == null) return 'أتممت القرآن كله مرة، والمراجعة تثبّته.';
  if (store.settings.newPaused) return 'الحفظ الجديد متوقف مؤقتًا. يعود التقدير عندما تستأنفه.';
  if (store.settings.memorizationDays.isEmpty) return 'خطتك الآن للمراجعة فقط، بلا حفظ جديد.';
  return null;
}

/// What the plan brings, at the top of its page: it follows every change of
/// the settings below it.
class ForecastCard extends StatelessWidget {
  const ForecastCard({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final forecast = store.forecast;
    final reason = noForecastReason(store);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: cardDecoration(
        context,
        radius: 24,
        color: Color.alphaBlend(colors.tint(AppColors.primary), colors.card),
        border: AppColors.primary.withValues(alpha: 0.3),
      ),
      child: reason != null || forecast == null
          ? Text(reason ?? '', style: text.bodyMedium)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('بهذه الخطة تُتمّ', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                ForecastLines(daysFor: forecast.daysFor),
                const SizedBox(height: 2),
                Text(
                  'تقدير لإتمام الحفظ أول مرة، يتغيّر مع خطتك.',
                  style: text.bodySmall?.copyWith(color: colors.textSecondary),
                ),
              ],
            ),
    );
  }
}

/// «تُتمّ القرآن كله في نحو سنتين»: the effect of [settings] before they are
/// saved.
String? forecastSentence(AppStore store, AppSettings settings) {
  final days = store.forecastWith(settings)?.daysFor(ForecastGoal.quran);
  return days == null ? null : 'تُتمّ القرآن كله في ${ArabicNumbers.formatEstimate(days)}';
}
