import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/haptics.dart';

/// Lets the user tick some of [surahs]; returns them in the order they were
/// ticked ([selected] first), or null when the sheet is closed.
Future<List<int>?> pickSurahs(
  BuildContext context, {
  required String title,
  required String confirm,
  required List<int> surahs,
  List<int> selected = const [],
  String? note,
  bool allowNone = false,
  String Function(int surahId)? detail,
}) =>
    showModalBottomSheet<List<int>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.kColors.background,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: _SurahPicker(
          title: title,
          confirm: confirm,
          surahs: surahs,
          selected: selected,
          note: note,
          allowNone: allowNone,
          detail: detail,
        ),
      ),
    );

class _SurahPicker extends StatefulWidget {
  final String title;
  final String confirm;
  final List<int> surahs;
  final List<int> selected;
  final String? note;
  final bool allowNone;
  final String Function(int surahId)? detail;

  const _SurahPicker({
    required this.title,
    required this.confirm,
    required this.surahs,
    required this.selected,
    required this.note,
    required this.allowNone,
    required this.detail,
  });

  @override
  State<_SurahPicker> createState() => _SurahPickerState();
}

class _SurahPickerState extends State<_SurahPicker> {
  late final List<int> _selected = [...widget.selected];

  void _toggle(int id) {
    Haptics.selection();
    setState(() => _selected.contains(id) ? _selected.remove(id) : _selected.add(id));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          child: Column(
            children: [
              Text(widget.title,
                  textAlign: TextAlign.center, style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              if (widget.note != null) ...[
                const SizedBox(height: 4),
                Text(widget.note!,
                    textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: colors.textSecondary)),
              ],
            ],
          ),
        ),
        Expanded(
          child: Material(
            type: MaterialType.transparency,
            child: ListView.builder(
              itemCount: widget.surahs.length,
              itemBuilder: (_, i) {
                final id = widget.surahs[i];
                final surah = QuranData.getSurahById(id);
                return CheckboxListTile(
                  value: _selected.contains(id),
                  onChanged: (_) => _toggle(id),
                  activeColor: AppColors.fill(AppColors.primary),
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text('${ArabicNumbers.toArabicDigits(id)}. ${surah.arabicName}', style: text.titleSmall),
                  subtitle: Text(
                    widget.detail?.call(id) ?? ArabicNumbers.formatVerseCount(surah.verseCount),
                    style: text.bodySmall?.copyWith(color: colors.textSecondary),
                  ),
                );
              },
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _selected.isEmpty && !widget.allowNone ? null : () => Navigator.of(context).pop(_selected),
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                child: Text(widget.confirm),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
