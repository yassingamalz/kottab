import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/surah_model.dart';
import 'package:kottab/utils/arabic_numbers.dart';

/// Surah + range picker. Start/end options are verse-set boundaries only,
/// so a session always covers whole sets.
class VerseRangeSelector extends StatelessWidget {
  final List<Surah> surahs;
  final int selectedSurahId;
  final int startVerse;
  final int endVerse;
  final ValueChanged<int> onSurahChanged;
  final void Function(int start, int end) onRangeChanged;

  const VerseRangeSelector({
    super.key,
    required this.surahs,
    required this.selectedSurahId,
    required this.startVerse,
    required this.endVerse,
    required this.onSurahChanged,
    required this.onRangeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final sets = QuranData.setsForSurah(selectedSurahId);
    final starts = sets.map((s) => s.startVerse).toList();
    final ends = sets.where((s) => s.endVerse >= startVerse).map((s) => s.endVerse).toList();
    final safeStart = starts.contains(startVerse) ? startVerse : starts.first;
    final safeEnd = ends.contains(endVerse) ? endVerse : ends.first;

    InputDecoration decoration(String label) => InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('نطاق الآيات', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          value: selectedSurahId,
          isExpanded: true,
          decoration: decoration('السورة'),
          items: [
            for (final surah in surahs)
              DropdownMenuItem(
                value: surah.id,
                child: Text(
                  '${ArabicNumbers.toArabicDigits(surah.id)}. ${surah.arabicName}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (v) {
            if (v != null) onSurahChanged(v);
          },
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                value: safeStart,
                isExpanded: true,
                decoration: decoration('من الآية'),
                items: [
                  for (final v in starts)
                    DropdownMenuItem(value: v, child: Text(ArabicNumbers.toArabicDigits(v))),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  onRangeChanged(v, safeEnd < v ? v : safeEnd);
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<int>(
                value: safeEnd,
                isExpanded: true,
                decoration: decoration('إلى الآية'),
                items: [
                  for (final v in ends)
                    DropdownMenuItem(value: v, child: Text(ArabicNumbers.toArabicDigits(v))),
                ],
                onChanged: (v) {
                  if (v != null) onRangeChanged(safeStart, v);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'تُقسَّم السورة إلى مجموعات ثابتة؛ اختر بداية ونهاية على حدود المجموعات.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.textTertiary),
        ),
      ],
    );
  }
}
