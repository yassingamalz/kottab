import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/data/quran_text.dart';
import 'package:kottab/models/mistake.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/screens/mistakes/recitation_screen.dart';
import 'package:kottab/services/mistake_wording.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/date_formatter.dart';
import 'package:kottab/widgets/mistakes/mistake_parts.dart';
import 'package:kottab/widgets/shared/forward_chevron.dart';
import 'package:kottab/widgets/shared/header_background.dart';
import 'package:kottab/widgets/shared/surface.dart';
import 'package:provider/provider.dart';

/// «مواضع الضعف»: the mistakes not corrected yet, most repeated first.
class WeakSpotsScreen extends StatelessWidget {
  const WeakSpotsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final mistakes = context.watch<AppStore>().mistakes;
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final open = [for (final m in mistakes) if (m.isOpen) m]..sort((a, b) {
        final byTimes = b.times.compareTo(a.times);
        return byTimes != 0 ? byTimes : b.lastDay.compareTo(a.lastDay);
      });
    final groups = [
      for (final g in MistakeGroup.values) (g.label, open.where((m) => m.kind?.group == g).length),
      ('ملاحظات', open.where((m) => m.kind?.group == null).length),
    ];
    final most = groups.fold(1, (max, g) => g.$2 > max ? g.$2 : max);

    Widget number(int n, String label, Color color) => Expanded(
          child: Column(
            children: [
              Text(ArabicNumbers.toArabicDigits(n),
                  style: text.headlineSmall?.copyWith(fontWeight: FontWeight.bold, color: colors.ink(color))),
              Text(label,
                  textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: colors.textSecondary)),
            ],
          ),
        );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(flexibleSpace: const HeaderBackground(), title: const Text('مواضع الضعف')),
        body: QuranTextBuilder(
          builder: (context, quran) => HeaderScroll(
            depth: 48,
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                  sliver: SliverList.list(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                        decoration: cardDecoration(context),
                        child: Row(
                          children: [
                            number(open.length, 'لم تُصحَّح بعد', AppColors.amber),
                            number(open.where((m) => m.state == MistakeState.repeating).length, 'تتكرر',
                                AppColors.danger),
                            number(mistakes.length - open.length, 'صُحِّحت', AppColors.primary),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (open.isNotEmpty) ...[
                        const SectionTitle('حسب النوع'),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.fromLTRB(14, 3, 14, 12),
                          decoration: cardDecoration(context),
                          child: Column(
                            children: [
                              for (final (label, n) in groups)
                                if (n > 0)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 9),
                                    child: Row(
                                      children: [
                                        Expanded(flex: 4, child: Text(label, style: text.bodyMedium)),
                                        Expanded(
                                          flex: 6,
                                          child: LinearProgressIndicator(
                                            value: n / most,
                                            minHeight: 7,
                                            borderRadius: BorderRadius.circular(4),
                                            color: AppColors.primary,
                                            backgroundColor: colors.track,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Text(ArabicNumbers.toArabicDigits(n),
                                            style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                                      ],
                                    ),
                                  ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        const SectionTitle('الأكثر تكرارًا'),
                      ] else
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Column(
                            children: [
                              const ArtIcon(Art.check, size: 80),
                              const SizedBox(height: 12),
                              Text('لا أخطاء تنتظر التصحيح',
                                  style: text.titleMedium?.copyWith(color: colors.textSecondary)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  sliver: SliverList.builder(
                    itemCount: open.length,
                    itemBuilder: (context, i) => _WeakSpot(mistake: open[i], quran: quran),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WeakSpot extends StatelessWidget {
  final Mistake mistake;
  final QuranText quran;
  const _WeakSpot({required this.mistake, required this.quran});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: cardDecoration(context, radius: 16),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _showDetails(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
            child: Row(
              children: [
                SizedBox(
                  width: MediaQuery.sizeOf(context).width * .24,
                  child: QuranWords(MistakeWording.snippet(mistake.spot, quran), size: 22, maxLines: 2),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(MistakeWording.title(mistake, quran),
                          style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                      Text(
                        '${MistakeWording.place(mistake.spot)} · ${ArabicNumbers.formatTimes(mistake.times)}',
                        style: text.bodySmall?.copyWith(color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                MistakeTag(mistake.state),
                const ForwardChevron(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Day by day what happened, with the way to its ayat and out of the list.
  Future<void> _showDetails(BuildContext context) async {
    final store = context.read<AppStore>();
    final note = MistakeWording.extraNote(mistake);
    final navigator = Navigator.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) {
        final colors = context.kColors;
        final text = Theme.of(context).textTheme;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        QuranWords(MistakeWording.snippet(mistake.spot, quran), size: 30),
                        Text(MistakeWording.title(mistake, quran),
                            textAlign: TextAlign.center,
                            style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                        Text(MistakeWording.place(mistake.spot),
                            textAlign: TextAlign.center,
                            style: text.bodySmall?.copyWith(color: colors.textSecondary)),
                        if (note.isNotEmpty) Text(note, textAlign: TextAlign.center, style: text.bodyMedium),
                        const SizedBox(height: 12),
                        for (final e in mistake.history.entries.toList().reversed)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(DateFormatter.getRelativeDateString(e.key, now: store.now),
                                      style: text.bodyMedium),
                                ),
                                Text(
                                  e.value ? 'حدث الخطأ' : 'صحيح',
                                  style: text.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: colors.ink(e.value ? AppColors.danger : AppColors.primary),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                PageActions(
                  child: Row(
                    children: [
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: colors.ink(AppColors.danger)),
                        onPressed: () => Navigator.of(context).pop('delete'),
                        child: const Text('حذف'),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.of(context).pop('open'),
                          child: const Text('افتح الآيات'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (action == 'open') {
      final spot = mistake.spot;
      final range = QuranData.snapRange(spot.surahId, spot.ayah, spot.lastAyah);
      await navigator.push<void>(MaterialPageRoute(
        builder: (_) =>
            RecitationScreen(surahId: spot.surahId, startVerse: range.start, endVerse: range.end),
      ));
    } else if (action == 'delete' && navigator.mounted) {
      final sure = await showDialog<bool>(
        context: navigator.context,
        builder: (context) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('حذف هذا الخطأ؟'),
            content: const Text('يُحذف مع تاريخه كله. إن كنت قرأته صحيحًا فاتركه: سيُعدّ مُصحَّحًا مع التكرار.'),
            actions: [
              TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('إلغاء')),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: context.kColors.ink(AppColors.danger)),
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('حذف'),
              ),
            ],
          ),
        ),
      );
      if (sure == true) await store.deleteMistake(mistake);
    }
  }
}
