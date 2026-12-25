import 'package:flutter/material.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/models/statistics_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/statistics_provider.dart';
import 'package:kottab/screens/mistakes/weak_spots_screen.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/date_formatter.dart';
import 'package:kottab/widgets/plan/forecast_card.dart';
import 'package:kottab/widgets/shared/circle_progress.dart';
import 'package:kottab/widgets/shared/forward_chevron.dart';
import 'package:kottab/widgets/stats/stats_widgets.dart';
import 'package:provider/provider.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StatisticsProvider>();
    final now = context.read<AppStore>().now;
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final s = provider.statistics;
    final mistakes = context.watch<AppStore>().mistakes;
    final openMistakes = mistakes.where((m) => m.isOpen).length;

    if (provider.isLoading) return const Center(child: CircularProgressIndicator());

    return Directionality(
      textDirection: TextDirection.rtl,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          StatsSection(
            title: 'نظرة عامة على التقدم',
            child: Row(
              children: [
                CircleProgress(
                  progress: s.quranPercentage,
                  color: AppColors.primary,
                  backgroundColor: colors.track,
                  size: 112,
                  strokeWidth: 9,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(ArabicNumbers.formatPercentage(s.quranPercentage),
                          style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold, height: 1.2)),
                      Text('من القرآن', style: text.labelSmall?.copyWith(color: colors.textSecondary)),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    children: [
                      StatRow(
                        label: 'آيات محفوظة',
                        value: ArabicNumbers.toArabicDigits(s.memorizedVerses),
                        note: 'من ${ArabicNumbers.formatVerseCount(Statistics.quranVerseCount)}',
                      ),
                      StatRow(label: 'آيات قيد الحفظ', value: ArabicNumbers.toArabicDigits(s.inProgressVerses)),
                      StatRow(label: 'سور مكتملة', value: ArabicNumbers.toArabicDigits(s.memorizedSurahs), last: true),
                    ],
                  ),
                ),
              ],
            ),
          ),
          StatsSection(
            title: 'الاستمرارية',
            child: Row(
              children: [
                Expanded(
                  child: MilestoneCard(
                    art: Art.flame,
                    title: 'التتابع الحالي',
                    value: ArabicNumbers.formatDayCount(s.currentStreak),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: MilestoneCard(
                    art: Art.trophy,
                    title: 'أطول تتابع',
                    value: ArabicNumbers.formatDayCount(s.longestStreak),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: MilestoneCard(
                    art: Art.calendar,
                    title: 'أيام النشاط',
                    value: ArabicNumbers.formatDayCount(s.daysActive),
                  ),
                ),
              ],
            ),
          ),
          const _ForecastSection(),
          if (mistakes.isNotEmpty)
            StatsSection(
              title: 'أخطاء التلاوة',
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.of(context)
                    .push<void>(MaterialPageRoute(builder: (_) => const WeakSpotsScreen())),
                child: Row(
                  children: [
                    const ArtIcon(Art.target),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('مواضع الضعف', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                          Text(
                            'لم تُصحَّح بعد: ${ArabicNumbers.toArabicDigits(openMistakes)}'
                            ' · صُحِّحت: ${ArabicNumbers.toArabicDigits(mistakes.length - openMistakes)}',
                            style: text.bodySmall?.copyWith(color: colors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const ForwardChevron(),
                  ],
                ),
              ),
            ),
          StatsSection(
            title: 'إحصائيات المراجعة',
            child: Column(
              children: [
                StatRow(label: 'إجمالي الجلسات', value: ArabicNumbers.toArabicDigits(s.totalSessions)),
                StatRow(label: 'جلسات المراجعة', value: ArabicNumbers.toArabicDigits(s.totalReviews)),
                StatRow(label: 'متوسط الجودة', value: ArabicNumbers.formatPercentage(s.averageQuality)),
                StatRow(
                  label: 'الأكثر مراجعة',
                  value: s.mostReviewedSetLabel.isEmpty
                      ? '—'
                      : '${ArabicNumbers.convertDigits(s.mostReviewedSetLabel)} (${ArabicNumbers.toArabicDigits(s.mostReviewedSetCount)})',
                ),
                StatRow(
                  label: 'آخر نشاط',
                  value: s.lastActivity == null ? '—' : DateFormatter.getRelativeDateString(s.lastActivity!, now: now),
                  last: true,
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text('الجلسات حسب اليوم', style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 8),
                WeeklyPattern(data: provider.weeklyPattern, maxValue: provider.maxDailySessions),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// «متى أُتمّ الحفظ؟»: by the plan, and by what the user really did. Side by
/// side and never mixed; the second only once there is enough to go by.
class _ForecastSection extends StatelessWidget {
  const _ForecastSection();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final text = Theme.of(context).textTheme;
    final soft = text.bodySmall?.copyWith(color: context.kColors.textSecondary);
    final bold = text.titleSmall?.copyWith(fontWeight: FontWeight.bold);
    final plan = store.forecast;
    final reason = noForecastReason(store);
    final pace = store.pastPace;
    final verses = pace?.versesPerDay.round() ?? 0;
    return StatsSection(
      title: 'متى أُتمّ الحفظ؟',
      child: reason != null || plan == null
          ? Text(reason ?? '', style: text.bodyMedium)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('إن سرت على خطتك', style: bold),
                Text(store.settings.paceLabel, style: soft),
                const SizedBox(height: 4),
                ForecastLines(daysFor: plan.daysFor),
                if (pace != null) ...[
                  const Divider(height: 24),
                  Text('بمعدّل حفظك في الأسابيع الأخيرة', style: bold),
                  Text(
                    verses < 1
                        ? 'أقل من آية في اليوم، مع أيام الراحة'
                        : 'نحو ${verses == 2 ? 'آيتين' : ArabicNumbers.formatVerseCount(verses)} في اليوم، مع أيام الراحة',
                    style: soft,
                  ),
                  const SizedBox(height: 4),
                  ForecastLines(daysFor: (g) => pace.daysFor(g, store.settings.newOrder, store.allSets)),
                ],
                const SizedBox(height: 6),
                Text('تقدير لإتمام الحفظ أول مرة، وليس موعدًا ملزمًا.', style: soft),
              ],
            ),
    );
  }
}
