import 'package:flutter/material.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/memorization_order.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/schedule_provider.dart';
import 'package:kottab/screens/plan/order_screen.dart';
import 'package:kottab/widgets/plan/forecast_card.dart';
import 'package:kottab/widgets/plan/plan_widgets.dart';
import 'package:kottab/widgets/plan/station_sheet.dart';
import 'package:kottab/widgets/schedule/pace_settings.dart';
import 'package:kottab/widgets/schedule/settings_item.dart';
import 'package:kottab/widgets/shared/custom_snackbar.dart';
import 'package:kottab/widgets/shared/custom_switch.dart';
import 'package:kottab/widgets/shared/header_background.dart';
import 'package:kottab/widgets/shared/surface.dart';
import 'package:provider/provider.dart';

/// «خطة الحفظ»: everything that shapes the plan, in one place.
class PlanScreen extends StatelessWidget {
  const PlanScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const PlanScreen()));

  /// «ترتيب المصحف · التالي: سورة البقرة، الآية ٦٨».
  static String orderSubtitle(AppStore store) {
    final order = store.settings.newOrder;
    final next = store.nextNewSet(order.on(store.now));
    final finishing = order.finishFirst;
    final unfinished = finishing != null && store.surahById(finishing).verseSets.any((s) => !s.isStarted);
    return [
      unfinished ? 'تُتمّ ${QuranData.getSurahById(finishing).arabicName}، ثم ${order.label}' : order.label,
      if (order != order.on(store.now)) 'يبدأ غدًا',
      if (next != null) 'التالي: ${MemorizationOrder.placeLabel(next.surahId, next.startVerse)}',
    ].join(' · ');
  }

  Future<void> _changeOrder(BuildContext context) async {
    final before = context.read<AppStore>().settings.newOrder;
    final done = await OrderScreen.open(context);
    if (!done || !context.mounted || context.read<AppStore>().settings.newOrder == before) return;
    showCustomSnackBar(context: context, message: 'تم تغيير ترتيب الحفظ', type: SnackBarType.success);
  }

  Future<void> _togglePause(BuildContext context) {
    final store = context.read<AppStore>();
    return store.settings.newPaused ? store.resumeNew() : askReviewOnly(context);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ScheduleProvider>();
    final store = context.watch<AppStore>();
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(flexibleSpace: const HeaderBackground(), title: const Text('خطة الحفظ')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const ForecastCard(),
            Container(
              decoration: cardDecoration(context, radius: 24),
              child: Column(
                children: [
                  PlanTile(
                    art: Art.bookmark,
                    title: 'ترتيب الحفظ',
                    subtitle: orderSubtitle(store),
                    onTap: () => _changeOrder(context),
                  ),
                  PlanTile(
                    art: Art.laneOld,
                    title: 'إيقاف الحفظ الجديد مؤقتًا',
                    subtitle: store.settings.newPaused ? PausedCard.detail(store) : 'تبقى المراجعات، وتستأنف متى شئت',
                    onTap: () => _togglePause(context),
                    trailing: CustomSwitch(
                      label: 'إيقاف الحفظ الجديد مؤقتًا',
                      value: store.settings.newPaused,
                      onChanged: (_) => _togglePause(context),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'عند إتمام سورة',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        SegmentedButton<bool>(
                          showSelectedIcon: false,
                          style: segmentedStyle(context),
                          segments: const [
                            ButtonSegment(value: true, label: Text('اسألني')),
                            ButtonSegment(value: false, label: Text('أُكمل مباشرة')),
                          ],
                          selected: {store.settings.askAfterSurah},
                          onSelectionChanged: (v) =>
                              store.updateSettings((s) => s.copyWith(askAfterSurah: v.single, clearStation: !v.single)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: cardDecoration(context, radius: 24),
              child: Column(
                children: [
                  PaceSettings(
                    unit: provider.paceUnit,
                    dailyVerseTarget: provider.dailyVerseTarget,
                    realDailyVerses: provider.realDailyVerses,
                    rubPerDay: provider.rubPerDay,
                    memorizationDays: provider.memorizationDays,
                    onUnitChanged: provider.setPaceUnit,
                    onDailyVerseTargetChanged: provider.setDailyVerseTarget,
                    onRubPerDayChanged: provider.setRubPerDay,
                    onMemorizationDaysChanged: provider.setMemorizationDays,
                  ),
                  if (provider.paceUnit == PaceUnit.ayat)
                    SettingsItem(
                      title: 'حجم مجموعة المراجعة',
                      description: 'آخر كم آية محفوظة تُراجع يوميًا',
                      value: provider.reviewWindowVerses,
                      minValue: AppSettings.minReviewWindowVerses,
                      maxValue: AppSettings.maxReviewWindowVerses,
                      onChanged: provider.setReviewWindowVerses,
                    )
                  else
                    SettingsItem(
                      title: 'مجموعة المراجعة',
                      description: 'آخر كم ربعًا محفوظًا يُراجع يوميًا',
                      value: provider.reviewWindowRubs,
                      minValue: AppSettings.minReviewWindowRubs,
                      maxValue: AppSettings.maxReviewWindowRubs,
                      formatValue: AppSettings.rubLabel,
                      onChanged: provider.setReviewWindowRubs,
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
          ],
        ),
      ),
    );
  }
}
