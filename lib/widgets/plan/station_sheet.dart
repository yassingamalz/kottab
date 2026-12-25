import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/memorization_order.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/screens/plan/order_screen.dart';
import 'package:kottab/screens/plan/plan_screen.dart';
import 'package:kottab/services/forecast_service.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/widgets/mistakes/mistake_parts.dart';
import 'package:kottab/widgets/plan/plan_widgets.dart';
import 'package:kottab/widgets/plan/surah_picker.dart';
import 'package:kottab/widgets/shared/surface.dart';
import 'package:provider/provider.dart';

enum _Choice { goOn, review, elsewhere, plan }

/// «أتممت سورة …»: what now? Closing it means going on as planned.
Future<void> showStation(BuildContext context, int surahId) async {
  final store = context.read<AppStore>();
  final choice = await showModalBottomSheet<_Choice>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.kColors.background,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => Directionality(textDirection: TextDirection.rtl, child: _Station(surahId)),
  );
  await store.closeStation();
  if (!context.mounted) return;
  switch (choice) {
    case _Choice.review:
      await askReviewOnly(context, finished: surahId);
    case _Choice.elsewhere:
      await OrderScreen.open(context);
    case _Choice.plan:
      await PlanScreen.open(context);
    case _Choice.goOn || null:
      break;
  }
}

/// Stops new material, after asking which surahs to repeat whole meanwhile
/// ([finished] is ticked). Closing the question changes nothing.
Future<void> askReviewOnly(BuildContext context, {int? finished}) async {
  final store = context.read<AppStore>();
  final started = [
    for (final s in store.surahs)
      if (s.verseSets.any((v) => v.isStarted)) s.id,
  ];
  final repeat = started.isEmpty
      ? const <int>[]
      : await pickSurahs(
          context,
          title: 'ماذا تراجع كاملًا؟',
          confirm: 'أوقف الحفظ الجديد',
          surahs: started,
          selected: [if (finished != null) finished],
          allowNone: true,
          note: 'تُراجع ما تختاره مرة كاملة، مجموعةً كل يوم، مع مراجعاتك المعتادة. '
              'ويتوقف الحفظ الجديد حتى تستأنفه أنت.',
        );
  if (repeat != null) await store.pauseNew(repeat: repeat);
}

class _Station extends StatelessWidget {
  final int surahId;
  const _Station(this.surahId);

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final next = store.nextNewSet();
    final milestone = store.stationMilestone(surahId);
    // The end of what the user chose: the rest is proposed, not taken for
    // granted.
    final chosen = store.settings.newOrder.chosenSurahs;
    final partEnded = next != null &&
        chosen.contains(surahId) &&
        chosen.every((id) => store.surahById(id).verseSets.every((s) => s.isStarted));
    final goal = next == null ? null : ForecastGoal.surah(next.surahId);
    final days = goal == null ? null : store.forecast?.daysFor(goal);
    final nextName = next == null ? '' : MemorizationOrder.placeLabel(next.surahId, next.startVerse);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ArtIcon(Art.trophy, size: 76),
            const SizedBox(height: 8),
            Text(
              'ما شاء الله! ${milestone.text}',
              textAlign: TextAlign.center,
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            // From the bundled text, never typed here.
            QuranTextBuilder(
              builder: (context, quran) => QuranWords('﴿${quran.ayah(54, 17).tokens.join(' ')}﴾', size: 21),
            ),
            Text('سورة القمر، الآية ١٧', style: text.bodySmall?.copyWith(color: colors.textSecondary)),
            const SizedBox(height: 14),
            Text(
              next == null
                  ? 'ستستمر مراجعاتك في مواعيدها لتثبيت ما حفظت.'
                  : partEnded
                      ? 'أتممت ما اخترته. نقترح أن تُكمل بقية المصحف، بدءًا من $nextName. فما رأيك؟'
                      : 'التالي: $nextName${days == null ? '' : '، وتُتمّها في ${ArabicNumbers.formatEstimate(days)}'}.',
              textAlign: TextAlign.center,
              style: text.bodyMedium,
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(_Choice.goOn),
                child: Text(next == null
                    ? 'الحمد لله'
                    : partEnded
                        ? 'أُكمل بقية المصحف'
                        : 'أُكمل الحفظ'),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              decoration: cardDecoration(context, radius: 24),
              child: Column(
                children: [
                  if (next != null) ...[
                    PlanTile(
                      art: Art.laneOld,
                      title: 'أكتفي بالمراجعة مؤقتًا',
                      subtitle: 'أثبّت ما حفظت، ثم أستأنف متى شئت',
                      onTap: () => Navigator.of(context).pop(_Choice.review),
                    ),
                    PlanTile(
                      art: Art.bookmark,
                      title: 'أبدأ من مكان آخر',
                      subtitle: 'سورة أو جزء أو ترتيب من عندي',
                      onTap: () => Navigator.of(context).pop(_Choice.elsewhere),
                    ),
                  ],
                  PlanTile(
                    art: Art.gauge,
                    title: 'أغيّر خطتي',
                    subtitle: 'المقدار والأيام',
                    onTap: () => Navigator.of(context).pop(_Choice.plan),
                    last: true,
                  ),
                ],
              ),
            ),
            if (next != null) ...[
              const SizedBox(height: 10),
              Text(
                'إن أغلقت هذه النافذة استمر الحفظ كما هو.',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: colors.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// On Home while new material is stopped: what is being repeated, and the way
/// back.
class PausedCard extends StatelessWidget {
  const PausedCard({super.key});

  /// «تراجع سورة البقرة كاملة: بقي ٦٠ آية، نحو ٣ أيام».
  static String detail(AppStore store) {
    final left = store.repeatLeft;
    if (left.surahs.isEmpty) return 'مراجعاتك مستمرة في مواعيدها. يمكنك استئناف الحفظ متى شئت.';
    final what = left.surahs.length == 1
        ? 'سورة ${QuranData.getSurahById(left.surahs.single).arabicName}'
        : ArabicNumbers.formatSurahCount(left.surahs.length);
    return 'المراجعة الكاملة: $what. الباقي ${ArabicNumbers.formatVerseCount(left.verses)}'
        ' في ${ArabicNumbers.formatEstimate(left.days)}.';
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final text = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      decoration: cardDecoration(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ArtIcon(Art.laneOld),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('الحفظ الجديد متوقف مؤقتًا', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                Text(detail(store), style: text.bodySmall?.copyWith(color: context.kColors.textSecondary)),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  // On this side the add button never covers it.
                  child: TextButton(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: store.resumeNew, child: const Text('استئناف الحفظ الجديد')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
