import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/data/quran_text.dart';
import 'package:kottab/models/mistake.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/screens/mistakes/earlier_mistakes_screen.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/haptics.dart';
import 'package:kottab/widgets/mistakes/mistake_parts.dart';
import 'package:kottab/widgets/mistakes/mistake_sheet.dart';
import 'package:kottab/widgets/mistakes/passage.dart';
import 'package:kottab/widgets/shared/header_background.dart';
import 'package:kottab/widgets/shared/surface.dart';
import 'package:provider/provider.dart';

/// «الفاتحة ١-٧»
String rangeTitle(int surahId, int startVerse, int endVerse) =>
    '${QuranData.getSurahById(surahId).arabicName} '
    '${ArabicNumbers.toArabicDigits(startVerse)}-${ArabicNumbers.toArabicDigits(endVerse)}';

/// The ayat of a session as text, to mark what went wrong: a word or a letter
/// of it, a forgotten part, or a whole ayah (its number).
class RecitationScreen extends StatefulWidget {
  final int surahId;
  final int startVerse;
  final int endVerse;

  const RecitationScreen({super.key, required this.surahId, required this.startVerse, required this.endVerse});

  @override
  State<RecitationScreen> createState() => _RecitationScreenState();
}

class _RecitationScreenState extends State<RecitationScreen> {
  /// Ayat uncovered one by one while the text is hidden.
  final Set<int> _uncovered = {};

  /// First word of the forgotten part being chosen.
  (int, int)? _partStart;

  bool _isCovered(AppStore store, int ayah) => store.settings.ayatHidden && !_uncovered.contains(ayah);

  void _toggleHidden(AppStore store) {
    setState(() {
      _uncovered.clear();
      _partStart = null;
    });
    store.updateSettings((s) => s.copyWith(ayatHidden: !s.ayatHidden));
  }

  Future<void> _onWord(QuranText text, int ayah, int word) async {
    final store = context.read<AppStore>();
    final start = _partStart;
    if (start != null) {
      setState(() => _partStart = null);
      Haptics.impact();
      // The same word twice: only that word was forgotten.
      final spot = start == (ayah, word)
          ? MistakeSpot(widget.surahId, ayah, word)
          : MistakeSpot.part(widget.surahId, start, (ayah, word));
      await store.markMistake(spot, MistakeKind.forgot);
      return;
    }
    Haptics.selection();
    final result = await showMistakeSheet(context, text: text, surahId: widget.surahId, ayah: ayah, word: word);
    if (mounted && result == MistakeSheetResult.choosePart) setState(() => _partStart = (ayah, word));
  }

  void _onAyah(QuranText text, int ayah) {
    if (_partStart != null) {
      // The number ends the ayah: the part goes up to its last word.
      _onWord(text, ayah, text.ayah(widget.surahId, ayah).words.length);
      return;
    }
    Haptics.selection();
    showMistakeSheet(context, text: text, surahId: widget.surahId, ayah: ayah);
  }

  /// Asks about the earlier mistakes, if there are any, and goes back.
  Future<void> _finish(AppStore store) async {
    final now = store.now;
    final mistakes = store.mistakesIn(widget.surahId, widget.startVerse, widget.endVerse);
    if (mistakes.any((m) => m.isDueOn(now))) {
      final done = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => EarlierMistakesScreen(
            surahId: widget.surahId, startVerse: widget.startVerse, endVerse: widget.endVerse),
      ));
      if (done != true) return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final now = store.now;
    final all = store.mistakesIn(widget.surahId, widget.startVerse, widget.endVerse);
    final due = [for (final m in all) if (m.isDueOn(now)) m];
    final today = all.where((m) => m.on(now) == true).length;
    final shown = [for (final m in all) if (m.isOpen) m];
    final repeating = due.where((m) => m.state == MistakeState.repeating).length;
    final hidden = store.settings.ayatHidden;
    final sets = QuranData.setsInRange(widget.surahId, widget.startVerse, widget.endVerse);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: PopScope(
        canPop: _partStart == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) setState(() => _partStart = null);
        },
        child: Scaffold(
          appBar: AppBar(
            flexibleSpace: const HeaderBackground(),
            title: Text(rangeTitle(widget.surahId, widget.startVerse, widget.endVerse)),
            actions: [
              TextButton.icon(
                onPressed: () => _toggleHidden(store),
                style: TextButton.styleFrom(foregroundColor: AppColors.onHeader),
                icon: Icon(hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 19),
                label: Text(hidden ? 'أظهر النص' : 'أخفِ النص'),
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: QuranTextBuilder(
            builder: (context, quran) => HeaderScroll(
              depth: 48,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                children: [
                  if (due.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: cardDecoration(context),
                      child: Row(
                        children: [
                          const ArtIcon(Art.target, size: 40),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${ArabicNumbers.formatMistakeCount(due.length)} من المرات السابقة',
                                    style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                                Text(
                                  repeating == 0
                                      ? 'انتبه لمواضعها هذه المرة'
                                      : 'يتكرر منها: ${ArabicNumbers.toArabicDigits(repeating)}',
                                  style: text.bodySmall?.copyWith(color: colors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  for (final set in sets)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
                      decoration: cardDecoration(context),
                      child: Passage(
                        text: quran,
                        surahId: widget.surahId,
                        startVerse: set.startVerse,
                        endVerse: set.endVerse,
                        mistakes: shown,
                        isCovered: (a) => _isCovered(store, a),
                        partStart: _partStart,
                        onWord: (a, w) => _onWord(quran, a, w),
                        onAyah: (a) => _onAyah(quran, a),
                        onCovered: (a) => setState(() => _uncovered.add(a)),
                      ),
                    ),
                  if (shown.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final s in [MistakeState.fresh, MistakeState.repeating, MistakeState.improving])
                          if (shown.any((m) => m.state == s)) MistakeTag(s),
                      ],
                    ),
                ],
              ),
            ),
          ),
          bottomNavigationBar: PageActions(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _partStart != null
                            ? 'أين ينتهي الجزء المنسي؟'
                            : today == 0
                                ? 'لا أخطاء اليوم'
                                : '${ArabicNumbers.formatMistakeCount(today)} اليوم',
                        style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        _partStart != null
                            ? 'المس آخر كلمة نسيتها'
                            : hidden
                                ? 'المس الآية لإظهارها'
                                : 'المس كلمة أو رقم آية لتحديد خطأ',
                        style: text.bodySmall?.copyWith(color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (_partStart != null)
                  OutlinedButton(onPressed: () => setState(() => _partStart = null), child: const Text('إلغاء'))
                else
                  FilledButton(onPressed: () => _finish(store), child: const Text('إنهاء')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
