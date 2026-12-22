import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/config/app_icons.dart';
import 'package:kottab/config/app_theme.dart';
import 'package:kottab/data/quran_text.dart';
import 'package:kottab/models/mistake.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/services/mistake_wording.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/haptics.dart';
import 'package:kottab/widgets/mistakes/mistake_parts.dart';
import 'package:provider/provider.dart';

/// What the sheet closed for.
enum MistakeSheetResult { done, choosePart }

/// Where in a word (or, with [word] null, for a whole ayah) the mistake was
/// and what kind. Every tap is stored at once, and a second one takes it back.
Future<MistakeSheetResult?> showMistakeSheet(
  BuildContext context, {
  required QuranText text,
  required int surahId,
  required int ayah,
  int? word,
}) {
  return showModalBottomSheet<MistakeSheetResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => MistakeSheet(text: text, surahId: surahId, ayah: ayah, word: word),
  );
}

class MistakeSheet extends StatefulWidget {
  final QuranText text;
  final int surahId;
  final int ayah;
  final int? word;

  const MistakeSheet({super.key, required this.text, required this.surahId, required this.ayah, this.word});

  @override
  State<MistakeSheet> createState() => _MistakeSheetState();
}

class _MistakeSheetState extends State<MistakeSheet> {
  static const _quick = [MistakeKind.forgot, MistakeKind.hesitated, MistakeKind.replaced, MistakeKind.similar];

  int? _letter;
  MistakeGroup? _group;

  /// The kind the written words belong to; null: they are a mistake of
  /// their own ([MistakeKind.note]).
  MistakeKind? _noteFor;
  final TextEditingController _note = TextEditingController();
  late final AppStore _store = context.read<AppStore>();

  MistakeSpot get _spot => MistakeSpot(widget.surahId, widget.ayah, widget.word, _letter);

  @override
  void initState() {
    super.initState();
    if (_isOn(_spot, MistakeKind.replaced)) _noteFor = MistakeKind.replaced;
    _showNote();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Mistake? _at(MistakeSpot spot, MistakeKind kind) {
    for (final m in _store.mistakes) {
      if (m.isAt(spot, kind)) return m;
    }
    return null;
  }

  bool _isOn(MistakeSpot spot, MistakeKind kind) => _at(spot, kind)?.on(_store.now) == true;

  /// The field follows the place and the kind it belongs to.
  void _showNote() {
    final m = _at(_spot, _noteFor ?? MistakeKind.note);
    _note.text = m?.on(_store.now) == true ? m!.note : '';
  }

  void _pickLetter(int? letter) {
    Haptics.selection();
    setState(() {
      _letter = _letter == letter ? null : letter;
      _noteFor = _letter == null && _isOn(_spot, MistakeKind.replaced) ? MistakeKind.replaced : null;
      _group = null;
      _showNote();
    });
  }

  void _toggle(MistakeKind kind) {
    final on = !_isOn(_spot, kind);
    Haptics.selection();
    _store.markMistake(_spot, kind, happened: on);
    // Marking must not hold up the recitation: a word needs two taps. A word
    // said instead can still be written, and a letter may have two mistakes.
    if (on && _letter == null && kind != MistakeKind.replaced) {
      Navigator.of(context).pop(MistakeSheetResult.done);
      return;
    }
    setState(() {
      _noteFor = on ? kind : null;
      _showNote();
    });
  }

  void _write(String value) {
    final text = value.trim();
    final kind = _noteFor ?? MistakeKind.note;
    _store.markMistake(_spot, kind, happened: kind != MistakeKind.note || text.isNotEmpty, note: text);
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AppStore>();
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final ayah = widget.text.ayah(widget.surahId, widget.ayah);
    final word = widget.word == null ? null : ayah.words[widget.word! - 1];
    final letters = word == null ? const <String>[] : QuranText.letters(word);
    final letter = _letter == null ? null : letters[_letter! - 1];
    final first = letter == null ? _quick : MistakeWording.suggestions(ayah, widget.word!, _letter!);
    final parts = [
      for (final m in _store.mistakes)
        if (word != null && m.spot.surahId == widget.surahId && m.spot.isPart && m.spot.coversWord(widget.ayah, widget.word!))
          if (m.isOpen || m.on(_store.now) == true) m,
    ];

    Widget heading(String title) => Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 7),
          child: Text(title, style: text.bodySmall?.copyWith(fontWeight: FontWeight.w600, color: colors.textSecondary)),
        );
    final noteField = Padding(
      padding: const EdgeInsets.only(top: 14),
      child: TextField(
        controller: _note,
        onChanged: _write,
        maxLength: 200,
        minLines: 1,
        maxLines: 3,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          isDense: true,
          counterText: '',
          hintText: switch (_noteFor) {
            MistakeKind.replaced => 'ماذا قلت بدلًا منها؟ (اختياري)',
            null => 'أو اكتب الخطأ بكلماتك',
            _ => 'ملاحظة (اختياري)',
          },
          prefixIcon: const Icon(Icons.edit_outlined, size: 19),
        ),
      ),
    );
    Widget chip(MistakeKind kind) {
      final m = _at(_spot, kind);
      return _Choice(
        MistakeWording.kindLabel(kind, letter: letter),
        selected: m?.on(_store.now) == true,
        earlier: m != null && m.isOpen ? m.state.color : null,
        onTap: () => _toggle(kind),
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .9),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 10, bottom: 2),
              decoration: BoxDecoration(color: colors.border, borderRadius: BorderRadius.circular(2)),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (word != null) ...[QuranWords(word, size: 32), const SizedBox(width: 12)],
                        Expanded(
                          child: Text(
                            MistakeWording.place(MistakeSpot(widget.surahId, widget.ayah)),
                            style: word == null
                                ? text.titleMedium?.copyWith(fontWeight: FontWeight.bold)
                                : text.bodySmall?.copyWith(color: colors.textSecondary),
                          ),
                        ),
                        IconButton(
                          tooltip: 'إغلاق',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    if (word != null) ...[
                      Text('أين الخطأ؟ اختر حرفًا، أو اترك الكلمة كلها.',
                          style: text.bodySmall?.copyWith(color: colors.textSecondary)),
                      const SizedBox(height: 8),
                      _letterTiles(letters),
                    ],
                    for (final m in parts) ...[
                      heading('ضمن جزء'),
                      _Choice(
                        MistakeWording.title(m, widget.text),
                        selected: m.on(_store.now) == true,
                        earlier: m.isOpen ? m.state.color : null,
                        onTap: () {
                          Haptics.selection();
                          _store.markMistake(m.spot, m.kind!, happened: m.on(_store.now) != true);
                        },
                      ),
                    ],
                    heading(letter == null
                        ? (word == null ? 'ما الخطأ في الآية كلها؟' : 'الكلمة كلها')
                        : 'المقترح لهذا الحرف: ${MistakeWording.letterName(word!, _letter!)}'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final k in first) chip(k),
                        if (word != null && letter == null)
                          _Choice(
                            'نسيت جزءًا من هنا…',
                            onTap: () => Navigator.of(context).pop(MistakeSheetResult.choosePart),
                          ),
                      ],
                    ),
                    // Right under the choice it belongs to, where it is seen.
                    if (_noteFor == MistakeKind.replaced) noteField,
                    heading('أنواع أخرى'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final g in MistakeGroup.values)
                          if (letter == null || g == MistakeGroup.tashkeel || g == MistakeGroup.tajweed)
                            _Choice(
                              g.label,
                              open: _group == g,
                              onTap: () => setState(() => _group = _group == g ? null : g),
                            ),
                      ],
                    ),
                    if (_group != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: colors.subtleFill, borderRadius: BorderRadius.circular(16)),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final k in MistakeKind.values)
                              if (k.group == _group && !first.contains(k)) chip(k),
                          ],
                        ),
                      ),
                    ],
                    if (_noteFor != MistakeKind.replaced) noteField,
                  ],
                ),
              ),
            ),
            PageActions(
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(MistakeSheetResult.done),
                  child: const Text('تم'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Large tiles instead of the letters in the text: many of those are only
  /// a few pixels wide. Up to six in a row.
  Widget _letterTiles(List<String> letters) {
    final perRow = letters.length <= 6 ? letters.length : (letters.length / 2).ceil();
    return Column(
      children: [
        for (var from = 0; from < letters.length; from += perRow) ...[
          if (from > 0) const SizedBox(height: 7),
          Row(
            children: [
              for (var i = from; i < from + perRow; i++) ...[
                if (i > from) const SizedBox(width: 7),
                Expanded(child: i < letters.length ? _letterTile(letters[i], i + 1) : const SizedBox()),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _letterTile(String letter, int number) {
    final colors = context.kColors;
    final chosen = _letter == number;
    final spot = MistakeSpot(widget.surahId, widget.ayah, widget.word, number);
    final here = [
      for (final m in _store.mistakes)
        if (m.spot == spot && m.isOpen) m,
    ];
    // A dagger alef or small wāw cannot stand alone: it gets a tatweel to sit on.
    final alone = RegExp('^[\u0670\u06E5\u06E6]').hasMatch(letter);
    return Semantics(
      button: true,
      selected: chosen,
      label: [
        MistakeWording.letterName(widget.text.word(widget.surahId, widget.ayah, widget.word!)!, number),
        if (here.isNotEmpty) ArabicNumbers.formatMistakeCount(here.length),
      ].join('، '),
      excludeSemantics: true,
      onTap: () => _pickLetter(number),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: chosen ? Color.alphaBlend(colors.tint(AppColors.primary), colors.card) : colors.subtleFill,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: chosen ? AppColors.primary : colors.border, width: chosen ? 2 : 1),
            ),
            child: InkWell(
              key: ValueKey('letter $number'),
              onTap: () => _pickLetter(number),
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 58,
                child: Center(
                  child: Text(
                    alone ? '\u0640$letter' : letter,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                        fontFamily: AppTheme.quranFontFamily, fontSize: 27, height: 1.7, color: colors.textPrimary),
                  ),
                ),
              ),
            ),
          ),
          if (here.isNotEmpty)
            PositionedDirectional(
              top: -6,
              end: -4,
              child: MistakeBadge(ArabicNumbers.toArabicDigits(here.length), color: worstOf(here).color),
            ),
        ],
      ),
    );
  }
}

/// A kind of mistake, or a family of them ([open] not null).
class _Choice extends StatelessWidget {
  final String label;
  final bool selected;

  /// Colour of an earlier mistake of this kind that is still open.
  final Color? earlier;
  final bool? open;
  final VoidCallback onTap;

  const _Choice(this.label, {this.selected = false, this.earlier, this.open, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final fill = AppColors.fill(AppColors.primary);
    final foreground = selected ? Colors.white : colors.textPrimary;
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? fill : colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? fill : earlier ?? colors.border, width: 1.2),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected)
                  const Padding(
                    padding: EdgeInsetsDirectional.only(end: 5),
                    child: Icon(AppIcons.check, size: 16, color: Colors.white),
                  )
                else if (earlier != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: Icon(AppIcons.history, size: 15, color: colors.ink(earlier!)),
                  ),
                Flexible(
                  child: Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: foreground)),
                ),
                if (open != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 4),
                    child: RotatedBox(
                      quarterTurns: open! ? 2 : 0,
                      child: Icon(AppIcons.chevronDown, size: 18, color: colors.textSecondary),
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
