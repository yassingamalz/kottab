import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/data/quran_text.dart';

/// The Quran text is a verbatim copy. If the checksum fails, do not change
/// the test: put the file back, or take the new one from tanzil.net, compare
/// it with a printed muṣḥaf and only then write its checksum here.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final source = File(QuranText.asset).readAsStringSync();
  final lines = const LineSplitter().convert(source).where((l) => l.isNotEmpty && !l.startsWith('#')).toList();
  final text = QuranText.parse(source);

  Iterable<(int, int, AyahText)> ayat() sync* {
    for (final s in QuranData.getAllSurahs()) {
      for (var a = 1; a <= s.verseCount; a++) {
        yield (s.id, a, text.ayah(s.id, a));
      }
    }
  }

  test('every character is the one of Tanzil Uthmani 1.1, with its notice', () {
    expect(sha256.convert(utf8.encode(lines.join('\n'))).toString(),
        'c3866e77825471311a353a733e4deb05db3d3bee20f5bcd5c1a15a78189971e8');
    expect(source, contains('Tanzil Quran Text (Uthmani, Version 1.1)'));
    expect(source, contains('This copyright notice shall be included in all verbatim copies'));
  });

  test('the app reads the same file and every surah has its ayat', () async {
    expect((await QuranText.load()).length, 6236);
    expect(text.length, 6236);
    expect(ayat().length, 6236);
  });

  test('what is shown is the text, with nothing added or lost', () {
    expect([
      for (final (s, a, t) in ayat())
        '$s|$a|${[if (t.basmala.isNotEmpty) t.basmala, ...t.tokens].join(' ')}',
    ], lines);
  });

  test('the basmala stands apart in 112 surahs and is ayah 1 of Al-Fatiha', () {
    final apart = [for (final (s, _, t) in ayat()) if (t.basmala.isNotEmpty) s];
    expect(apart, hasLength(112));
    expect(apart, isNot(contains(1)));
    expect(apart, isNot(contains(9)));
    expect(text.ayah(1, 1).words, hasLength(4));
    expect(text.ayah(2, 1).words, hasLength(1));
  });

  test('letters put together give every word back, and a drawn letter keeps its marks', () {
    var words = 0;
    for (final (_, _, t) in ayat()) {
      words += t.words.length;
      for (final w in t.words) {
        expect(QuranText.letters(w).join(), w);
        for (final r in QuranText.letterRanges(w)) {
          final (from, to) = QuranText.toClusters(w, r);
          expect(from <= r.$1 && to >= r.$2, isTrue, reason: w);
        }
      }
    }
    expect(words, 77433);
  });

  test('the bundled font has a glyph for every sign of the text', () async {
    final font = await rootBundle.load('assets/fonts/Amiri-Regular.ttf');
    final covered = _codePoints(font);
    final needed = {for (final l in lines) ...l.split('|')[2].runes, 0x6DD, for (var d = 0x660; d < 0x66A; d++) d};
    expect(needed.difference(covered), isEmpty);
  });
}

/// Code points of the format 4 and 12 subtables of a TrueType `cmap`.
Set<int> _codePoints(ByteData f) {
  final out = <int>{};
  for (var i = 0; i < f.getUint16(4); i++) {
    final record = 12 + i * 16;
    if (f.getUint32(record) != 0x636D6170) continue; // cmap
    final cmap = f.getUint32(record + 8);
    for (var t = 0; t < f.getUint16(cmap + 2); t++) {
      final sub = cmap + f.getUint32(cmap + 4 + t * 8 + 4);
      if (f.getUint16(sub) == 12) {
        for (var g = 0; g < f.getUint32(sub + 12); g++) {
          final at = sub + 16 + g * 12;
          for (var c = f.getUint32(at); c <= f.getUint32(at + 4); c++) {
            out.add(c);
          }
        }
      } else if (f.getUint16(sub) == 4) {
        final count = f.getUint16(sub + 6) ~/ 2;
        for (var s = 0; s < count; s++) {
          final (end, start) = (f.getUint16(sub + 14 + s * 2), f.getUint16(sub + 16 + (count + s) * 2));
          for (var c = start; c <= end && c != 0xFFFF; c++) {
            out.add(c);
          }
        }
      }
    }
  }
  return out;
}
