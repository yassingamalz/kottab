import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/config/app_theme.dart';
import 'package:kottab/data/quran_text.dart';
import 'package:kottab/models/mistake.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/widgets/mistakes/mistake_parts.dart';

/// Ayat as running text, exactly as in the source, with the mistakes painted
/// behind the words. Covered ayat show only their numbers.
class Passage extends StatefulWidget {
  final QuranText text;
  final int surahId;
  final int startVerse;
  final int endVerse;

  /// Mistakes to show; the others in the list are ignored.
  final List<Mistake> mistakes;

  final bool Function(int ayah) isCovered;

  /// First word of a part being chosen: (ayah, word).
  final (int, int)? partStart;

  final void Function(int ayah, int word) onWord;
  final ValueChanged<int> onAyah;
  final ValueChanged<int> onCovered;

  const Passage({
    super.key,
    required this.text,
    required this.surahId,
    required this.startVerse,
    required this.endVerse,
    required this.mistakes,
    required this.isCovered,
    required this.partStart,
    required this.onWord,
    required this.onAyah,
    required this.onCovered,
  });

  @override
  State<Passage> createState() => PassageState();
}

/// A run of the string: a word, or the number of an ayah ([word] 0).
typedef _Run = ({int ayah, int word, int start, int end});

class PassageState extends State<Passage> {
  final TextPainter _painter = TextPainter(textDirection: TextDirection.rtl, textAlign: TextAlign.center);
  List<_Run> _runs = const [];

  @override
  void dispose() {
    _painter.dispose();
    super.dispose();
  }

  void _layout(BuildContext context, double width) {
    final color = context.kColors.textPrimary;
    final string = StringBuffer();
    final spans = <InlineSpan>[];
    final runs = <_Run>[];
    for (var a = widget.startVerse; a <= widget.endVerse; a++) {
      final ayah = widget.text.ayah(widget.surahId, a);
      final covered = widget.isCovered(a);
      if (ayah.basmala.isNotEmpty) {
        final line = '${ayah.basmala}\n';
        string.write(line);
        spans.add(TextSpan(text: line));
      }
      final from = string.length;
      var word = 0;
      for (final token in ayah.tokens) {
        if (QuranText.isWord(token)) {
          runs.add((ayah: a, word: ++word, start: string.length, end: string.length + token.length));
        }
        string.write('$token ');
      }
      spans.add(TextSpan(
        text: string.toString().substring(from),
        style: covered ? const TextStyle(color: Colors.transparent) : null,
      ));
      final number = '\u06DD${ArabicNumbers.toArabicDigits(a)}';
      runs.add((ayah: a, word: 0, start: string.length, end: string.length + number.length));
      string.write('$number ');
      spans.add(TextSpan(text: '$number '));
    }
    _runs = runs;
    _painter
      ..text = TextSpan(
        style: TextStyle(fontFamily: AppTheme.quranFontFamily, fontSize: 27, height: 2, color: color),
        children: spans,
      )
      ..textScaler = MediaQuery.textScalerOf(context)
      ..layout(minWidth: width, maxWidth: width);
  }

  Rect _box(int start, int end) => _painter
      .getBoxesForSelection(TextSelection(baseOffset: start, extentOffset: end))
      .map((b) => b.toRect())
      .fold(Rect.zero, (a, b) => a == Rect.zero ? b : a.expandToInclude(b));

  /// Where word [word] of [ayah] is on the widget (0: the number of the ayah).
  Rect rectOf(int ayah, int word) {
    final run = _runs.firstWhere((r) => r.ayah == ayah && r.word == word);
    return _box(run.start, run.end);
  }

  void _tap(Offset at) {
    // The word whose box is nearest, so a tap between two lines still counts.
    final offset = _painter.getPositionForOffset(at).offset;
    _Run? best;
    var distance = double.infinity;
    for (final r in _runs) {
      if (offset < r.start - 12 || offset > r.end + 12) continue;
      final box = _box(r.start, r.end);
      final dx = (box.left - at.dx).clamp(0, double.infinity) + (at.dx - box.right).clamp(0, double.infinity);
      final dy = (box.top - at.dy).clamp(0, double.infinity) + (at.dy - box.bottom).clamp(0, double.infinity);
      if (dx + dy < distance) {
        distance = (dx + dy).toDouble();
        best = r;
      }
    }
    if (best == null || distance > 24) return;
    _open(best);
  }

  void _open(_Run run) {
    if (widget.isCovered(run.ayah)) {
      widget.onCovered(run.ayah);
    } else if (run.word == 0) {
      widget.onAyah(run.ayah);
    } else {
      widget.onWord(run.ayah, run.word);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        _layout(context, box.maxWidth);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: (d) => _tap(d.localPosition),
          child: CustomPaint(
            size: Size(box.maxWidth, _painter.height),
            painter: _PassagePainter(this, widget, context.kColors),
          ),
        );
      },
    );
  }
}

class _PassagePainter extends CustomPainter {
  final PassageState state;
  final Passage passage;
  final KottabColors colors;
  _PassagePainter(this.state, this.passage, this.colors);

  RRect _behind(Rect word) {
    final line = state._painter.preferredLineHeight;
    return RRect.fromRectAndRadius(
      Rect.fromLTRB(word.left - 3, word.top + line * .10, word.right + 3, word.bottom - line * .04),
      const Radius.circular(10),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final badges = <(Offset, int, Color)>[];
    final covers = <Rect>[];
    var coveredAyah = 0;
    for (final run in state._runs) {
      final (a, w) = (run.ayah, run.word);
      if (passage.isCovered(a)) {
        if (w == 0) continue;
        final box = state._box(run.start, run.end);
        // One bar a line, so the cover does not tell the words apart.
        if (coveredAyah == a && covers.last.top == box.top) {
          covers.last = covers.last.expandToInclude(box);
        } else {
          covers.add(box);
        }
        coveredAyah = a;
        continue;
      }
      final here = [
        for (final m in passage.mistakes)
          if (w == 0 ? m.spot.ayah == a && m.spot.word == null : m.spot.word != null && m.spot.coversWord(a, w)) m,
      ];
      final chosen = passage.partStart == (a, w) && w != 0;
      if (here.isEmpty && !chosen) continue;
      final box = state._box(run.start, run.end);
      final behind = _behind(box);
      if (here.isNotEmpty) {
        final color = worstOf(here).color;
        canvas.drawRRect(behind, Paint()..color = colors.tint(color));
        final word = w == 0 ? null : passage.text.word(passage.surahId, a, w)!;
        final letters = word == null ? const <(int, int)>[] : QuranText.letterRanges(word);
        for (final m in here) {
          final l = m.spot.letter;
          if (l == null || l > letters.length) continue;
          final (from, to) = QuranText.toClusters(word!, letters[l - 1]);
          var mark = state._box(run.start + from, run.start + to);
          // Two letters drawn as one shape: the whole word is marked.
          if (mark.width < 1) mark = box;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(mark.left, behind.bottom - 5, mark.right, behind.bottom - 1.5),
              const Radius.circular(2),
            ),
            Paint()..color = colors.ink(color),
          );
        }
        final own = here.where((m) => !m.spot.isPart).length;
        if (own > 1) badges.add((Offset(behind.left + 2, behind.top + 3), own, color));
      }
      if (chosen) {
        canvas.drawRRect(
          behind,
          Paint()
            ..color = AppColors.primary
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
    for (final box in covers) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(box.left, box.top + box.height * .22, box.right, box.bottom - box.height * .14),
          const Radius.circular(10),
        ),
        Paint()..color = colors.border,
      );
    }
    state._painter.paint(canvas, Offset.zero);
    for (final (center, n, color) in badges) {
      canvas.drawCircle(center, 9, Paint()..color = AppColors.fill(color));
      final number = TextPainter(
        text: TextSpan(
          text: ArabicNumbers.toArabicDigits(n),
          style: const TextStyle(
              fontFamily: 'Cairo', fontSize: 11, height: 1.2, fontWeight: FontWeight.w700, color: Colors.white),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      number.paint(canvas, center - Offset(number.width / 2, number.height / 2));
      number.dispose();
    }
  }

  @override
  bool shouldRepaint(_PassagePainter old) => true;

  /// The screen reader goes word by word; a covered ayah is one button.
  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
        final out = <CustomPainterSemantics>[];
        for (final run in state._runs) {
          final covered = passage.isCovered(run.ayah);
          if (covered && run.word != 0) continue;
          final number = ArabicNumbers.toArabicDigits(run.ayah);
          final marks = passage.mistakes
              .where((m) => run.word == 0
                  ? m.spot.ayah == run.ayah && m.spot.word == null
                  : m.spot.word != null && m.spot.coversWord(run.ayah, run.word))
              .length;
          out.add(CustomPainterSemantics(
            rect: state._box(run.start, run.end),
            properties: SemanticsProperties(
              label: [
                if (covered)
                  'الآية $number مخفية'
                else if (run.word == 0)
                  'الآية $number'
                else
                  passage.text.word(passage.surahId, run.ayah, run.word)!,
                if (!covered && marks > 0) ArabicNumbers.formatMistakeCount(marks),
              ].join('، '),
              button: true,
              textDirection: TextDirection.rtl,
              onTap: () => state._open(run),
            ),
          ));
        }
        return out;
      };

  @override
  bool shouldRebuildSemantics(_PassagePainter old) => true;
}
