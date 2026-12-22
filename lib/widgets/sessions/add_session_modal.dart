import 'package:flutter/material.dart';
import 'package:kottab/config/app_icons.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/session_provider.dart';
import 'package:kottab/screens/mistakes/recitation_screen.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/widgets/sessions/session_quality_selector.dart';
import 'package:kottab/widgets/sessions/session_type_selector.dart';
import 'package:kottab/widgets/sessions/verse_range_selector.dart';
import 'package:kottab/widgets/shared/forward_chevron.dart';
import 'package:provider/provider.dart';

/// Bottom sheet that edits [SessionProvider.draft] and saves it.
/// Pops with the [RecordResult] on success.
class AddSessionModal extends StatefulWidget {
  const AddSessionModal({super.key});

  @override
  State<AddSessionModal> createState() => _AddSessionModalState();
}

class _AddSessionModalState extends State<AddSessionModal> {
  late final TextEditingController _notesController;
  String? _error;

  @override
  void initState() {
    super.initState();
    final draft = context.read<SessionProvider>().draft;
    _notesController = TextEditingController(text: draft?.notes ?? '');
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _save(SessionProvider provider) async {
    setState(() => _error = null);
    final result = await provider.save();
    if (!mounted) return;
    if (result == null) {
      setState(() => _error = 'حدث خطأ أثناء تسجيل الجلسة. يرجى المحاولة مرة أخرى.');
      return;
    }
    Navigator.of(context).pop<RecordResult>(result);
  }

  void _cancel(SessionProvider provider) {
    provider.clear();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    return Consumer<SessionProvider>(
      builder: (context, provider, _) {
        final draft = provider.draft;
        if (draft == null) return const SizedBox.shrink();
        final covered = provider.coveredSets;
        final suggested = provider.suggestedType;
        // Split screen with the keyboard open: only the form and its buttons.
        final short =
            MediaQuery.sizeOf(context).height * 0.9 - MediaQuery.viewInsetsOf(context).bottom < 240;

        return Directionality(
          textDirection: TextDirection.rtl,
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.9,
            ),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 12,
              bottom: 16 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!short) ...[
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'تسجيل جلسة',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        tooltip: 'إغلاق',
                        onPressed: provider.isSaving ? null : () => _cancel(provider),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const Divider(),
                ],
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SessionTypeSelector(
                          selected: draft.type,
                          suggested: suggested,
                          onSelected: provider.updateType,
                        ),
                        const SizedBox(height: 14),
                        VerseRangeSelector(
                          surahs: provider.surahs,
                          selectedSurahId: draft.surahId,
                          startVerse: draft.startVerse,
                          endVerse: draft.endVerse,
                          onSurahChanged: provider.updateSurah,
                          onRangeChanged: provider.updateRange,
                        ),
                        const SizedBox(height: 10),
                        _CoveredSetsSummary(covered: covered),
                        const SizedBox(height: 10),
                        _MistakesRow(surahId: draft.surahId, startVerse: draft.startVerse, endVerse: draft.endVerse),
                        const SizedBox(height: 14),
                        SessionQualitySelector(
                          quality: draft.quality,
                          onQualityChanged: provider.updateQuality,
                        ),
                        const SizedBox(height: 14),
                        Text('ملاحظات (اختياري)',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _notesController,
                          onChanged: provider.updateNotes,
                          minLines: 1,
                          maxLines: 3,
                          maxLength: 300,
                          textInputAction: TextInputAction.done,
                          decoration: InputDecoration(
                            hintText: 'أضف ملاحظات حول الجلسة...',
                            counterText: '',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Text(_error!,
                              style: TextStyle(color: Theme.of(context).colorScheme.error)),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: provider.isSaving ? null : () => _cancel(provider),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('إلغاء'),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: provider.isSaving || covered.isEmpty
                            ? null
                            : () => _save(provider),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.fill(AppColors.primary),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: provider.isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(AppIcons.check),
                        label: const Text('حفظ'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Opens the ayat of the session to mark mistakes in them. Optional: a
/// session can be saved without it, and then says nothing about them.
class _MistakesRow extends StatelessWidget {
  final int surahId;
  final int startVerse;
  final int endVerse;
  const _MistakesRow({required this.surahId, required this.startVerse, required this.endVerse});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final mistakes = store.mistakesIn(surahId, startVerse, endVerse);
    final today = mistakes.where((m) => m.on(store.now) == true).length;
    final waiting = mistakes.where((m) => m.isDueOn(store.now) && m.on(store.now) == null).length;
    final detail = [
      if (today > 0) '${ArabicNumbers.formatMistakeCount(today)} اليوم',
      if (waiting > 0) 'من قبل: ${ArabicNumbers.formatMistakeCount(waiting)}',
    ].join(' · ');
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(
          builder: (_) => RecitationScreen(surahId: surahId, startVerse: startVerse, endVerse: endVerse),
        )),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              const ArtIcon(Art.quran, size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الآيات والأخطاء', style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                    Text(
                      detail.isEmpty ? 'حدّد أين أخطأت (اختياري)' : detail,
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
    );
  }
}

class _CoveredSetsSummary extends StatelessWidget {
  final List covered;
  const _CoveredSetsSummary({required this.covered});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final verses = covered.fold<int>(0, (s, set) => s + (set.verseCount as int));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.subtleFill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${ArabicNumbers.formatSetCount(covered.length)} · ${ArabicNumbers.formatVerseCount(verses)}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          Wrap(
            spacing: 4,
            children: [
              for (final set in covered)
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: set.isMemorized
                        ? AppColors.primary
                        : set.isStarted
                            ? AppColors.amber
                            : colors.border,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
