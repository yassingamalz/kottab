import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// One ayah of the text: its tokens exactly as they stand in the file, split
/// at the spaces. Pause marks, ۞ and ۩ are tokens but not words.
class AyahText {
  /// The basmala in front of the first ayah of a surah, shown on a line of
  /// its own and not part of the words. Empty elsewhere (it *is* ayah 1 of
  /// Al-Fatiha).
  final String basmala;
  final List<String> tokens;
  final List<String> words;

  AyahText._(this.basmala, this.tokens) : words = [for (final t in tokens) if (QuranText.isWord(t)) t];

  factory AyahText._parse(int surahId, int ayah, String raw) {
    final tokens = raw.split(' ');
    if (ayah != 1 || surahId == 1 || surahId == 9) return AyahText._('', tokens);
    return AyahText._(tokens.take(4).join(' '), tokens.sublist(4));
  }
}

/// The Uthmani text of the Tanzil project (Ḥafṣ), bundled verbatim and read
/// when an ayah is first shown. The app never changes it: marks are painted
/// behind it. `quran_text_test.dart` compares it with a known checksum.
class QuranText {
  QuranText._(this._ayat);

  static const String asset = 'assets/quran/quran-uthmani.txt';

  /// Stored with the mistakes: their places count the words of this version.
  static const String version = 'tanzil-uthmani-1.1';

  static QuranText? _loaded;

  /// The text if it has been read already.
  static QuranText? get instance => _loaded;

  static Future<QuranText> load() async {
    if (_loaded != null) return _loaded!;
    final data = await rootBundle.load(asset);
    return _loaded ??= QuranText.parse(utf8.decode(Uint8List.sublistView(data)));
  }

  /// Lines of `surah|ayah|text`; the copyright notice at the end has none.
  factory QuranText.parse(String source) {
    final ayat = <(int, int), AyahText>{};
    for (final line in const LineSplitter().convert(source)) {
      if (line.isEmpty || line.startsWith('#')) continue;
      final parts = line.split('|');
      final (surah, ayah) = (int.parse(parts[0]), int.parse(parts[1]));
      ayat[(surah, ayah)] = AyahText._parse(surah, ayah, parts[2]);
    }
    return QuranText._(ayat);
  }

  final Map<(int, int), AyahText> _ayat;

  int get length => _ayat.length;

  AyahText ayah(int surahId, int ayah) => _ayat[(surahId, ayah)]!;

  /// Word number [word] (from 1), or null when there is no such word.
  String? word(int surahId, int ayah, int word) {
    final words = _ayat[(surahId, ayah)]?.words;
    return words == null || word < 1 || word > words.length ? null : words[word - 1];
  }

  /// The words from ([ayah], [word]) to ([endAyah], [endWord]).
  List<String> wordsBetween(int surahId, int ayah, int word, int endAyah, int endWord) => [
        for (var a = ayah; a <= endAyah; a++)
          for (final (i, w) in this.ayah(surahId, a).words.indexed)
            if ((a > ayah || i + 1 >= word) && (a < endAyah || i + 1 <= endWord)) w,
      ];

  static bool _isLetter(int c) =>
      (c >= 0x621 && c <= 0x63A) || (c >= 0x641 && c <= 0x64A) || c == 0x671;

  static bool isWord(String token) => token.codeUnits.any(_isLetter);

  /// Where the letters of [word] are (UTF-16, start and end), each with its
  /// marks. They are not Unicode graphemes: a dagger alef, a small wāw and a
  /// small yāʾ are letters of their own, because a madd can be wrong on them.
  static List<(int, int)> letterRanges(String word) {
    final starts = <int>[];
    for (var i = 0; i < word.length; i++) {
      final c = word.codeUnitAt(i);
      final afterTatweel = i > 0 && word.codeUnitAt(i - 1) == 0x640;
      if (_isLetter(c) || c == 0x640 || ((c == 0x6E5 || c == 0x6E6 || c == 0x670) && !afterTatweel)) {
        starts.add(i);
      }
    }
    if (starts.isEmpty) return [(0, word.length)];
    starts[0] = 0;
    return [
      for (final (i, s) in starts.indexed) (s, i + 1 < starts.length ? starts[i + 1] : word.length),
    ];
  }

  static List<String> letters(String word) =>
      [for (final (a, b) in letterRanges(word)) word.substring(a, b)];

  /// [range] widened to whole graphemes: the text layout has boxes only for
  /// those.
  static (int, int) toClusters(String word, (int, int) range) {
    var (start, end) = range;
    var i = 0;
    for (final cluster in word.characters) {
      final next = i + cluster.length;
      if (i < range.$1 && next > range.$1) start = i;
      if (i < range.$2 && next > range.$2) end = next;
      i = next;
    }
    return (start, end);
  }
}
