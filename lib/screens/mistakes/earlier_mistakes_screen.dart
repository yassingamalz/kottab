import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/config/app_icons.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/data/quran_text.dart';
import 'package:kottab/models/mistake.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/screens/mistakes/recitation_screen.dart';
import 'package:kottab/services/mistake_wording.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/haptics.dart';
import 'package:kottab/widgets/mistakes/mistake_parts.dart';
import 'package:kottab/widgets/shared/header_background.dart';
import 'package:kottab/widgets/shared/surface.dart';
import 'package:provider/provider.dart';

/// After a recitation: did each earlier mistake of these ayat happen again?
/// One without an answer stays as it was. Pops with true to go on.
class EarlierMistakesScreen extends StatelessWidget {
  final int surahId;
  final int startVerse;
  final int endVerse;

  const EarlierMistakesScreen({
    super.key,
    required this.surahId,
    required this.startVerse,
    required this.endVerse,
  });

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final now = store.now;
    final due = [for (final m in store.mistakesIn(surahId, startVerse, endVerse)) if (m.isDueOn(now)) m];
    final open = [for (final m in due) if (m.on(now) == null) m];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(flexibleSpace: const HeaderBackground(), title: const Text('الأخطاء السابقة')),
        body: QuranTextBuilder(
          builder: (context, quran) => HeaderScroll(
            depth: 48,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
              children: [
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: cardDecoration(context),
                  child: Row(
                    children: [
                      const ArtIcon(Art.laneRecent, size: 40),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('كيف كانت هذه المرة؟', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                            Text(
                              '${rangeTitle(surahId, startVerse, endVerse)}. يُصحَّح الخطأ بعد '
                              '${ArabicNumbers.formatTimes(Mistake.repetitionsToCorrect)} صحيحة في أيام مختلفة.',
                              style: text.bodySmall?.copyWith(color: colors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                for (final m in due) _EarlierMistake(mistake: m, quran: quran),
              ],
            ),
          ),
        ),
        bottomNavigationBar: PageActions(
          child: Row(
            children: [
              if (open.isNotEmpty) ...[
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12)),
                    onPressed: () {
                      Haptics.impact();
                      store.answerMistakesCorrect(open);
                    },
                    child: const Text('الباقي صحيح'),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('متابعة')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EarlierMistake extends StatelessWidget {
  final Mistake mistake;
  final QuranText quran;
  const _EarlierMistake({required this.mistake, required this.quran});

  @override
  Widget build(BuildContext context) {
    final store = context.read<AppStore>();
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final answer = mistake.on(store.now);
    final note = MistakeWording.extraNote(mistake);

    Widget button(String label, IconData icon, Color color, bool value) {
      final on = answer == value;
      return Expanded(
        child: Semantics(
          selected: on,
          child: Material(
            color: on ? AppColors.fill(color) : colors.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: on ? AppColors.fill(color) : colors.border, width: 1.2),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                Haptics.selection();
                store.answerMistake(mistake, on ? null : value);
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 46),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 17, color: on ? Colors.white : colors.ink(color)),
                    const SizedBox(width: 6),
                    Text(label,
                        style: TextStyle(fontWeight: FontWeight.w600, color: on ? Colors.white : colors.textPrimary)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      decoration: cardDecoration(context),
      child: Column(
        children: [
          Row(
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(minWidth: 66, maxWidth: MediaQuery.sizeOf(context).width * .3),
                child: QuranWords(MistakeWording.snippet(mistake.spot, quran), size: 23, maxLines: 2),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(MistakeWording.title(mistake, quran),
                        style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                    if (note.isNotEmpty) Text(note, style: text.bodySmall),
                    Text(MistakeWording.history(mistake),
                        style: text.bodySmall?.copyWith(color: colors.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Column(
                children: [
                  MistakeTag(mistake.state),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (var i = 0; i < Mistake.repetitionsToCorrect; i++)
                        Container(
                          width: 9,
                          height: 9,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i < mistake.clean ? AppColors.primary : null,
                            border: Border.all(
                                color: i < mistake.clean ? AppColors.primary : colors.textTertiary, width: 1.2),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              button('صحيح', AppIcons.check, AppColors.primary, false),
              const SizedBox(width: 8),
              button('تكرر', AppIcons.rotateCcw, AppColors.danger, true),
            ],
          ),
        ],
      ),
    );
  }
}
