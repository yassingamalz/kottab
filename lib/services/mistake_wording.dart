import 'package:kottab/data/quran_data.dart';
import 'package:kottab/data/quran_text.dart';
import 'package:kottab/models/mistake.dart';
import 'package:kottab/utils/arabic_numbers.dart';

/// Mistakes in words, and the kinds that the written signs suggest for a
/// letter. The suggestions only save taps: every kind can always be chosen,
/// and the app never says that a recitation is wrong. Follows Ḥafṣ.
class MistakeWording {
  MistakeWording._();

  static const String _throat = 'ءأإؤئهعحغخٱ';
  static const String _idgham = 'يىرملون';
  static const String _qalqala = 'قطبجد';
  static const String _heavy = 'خصضغطقظر';

  static const String _fatha = '\u064E', _damma = '\u064F', _kasra = '\u0650';
  static const String _shadda = '\u0651', _sukun = '\u0652', _madda = '\u0653', _dagger = '\u0670';
  static final RegExp _tanween = RegExp('[\u064B-\u064D]');
  static final RegExp _smallMeem = RegExp('[\u06E2\u06ED]');
  static final RegExp _smallVowel = RegExp('[\u0670\u06E5\u06E6]');

  /// The vowel written on [letter], as a kind; null when there is none.
  static MistakeKind? vowelOf(String letter) {
    if (letter.contains(_fatha)) return MistakeKind.fatha;
    if (letter.contains(_damma)) return MistakeKind.damma;
    if (letter.contains(_kasra)) return MistakeKind.kasra;
    if (letter.contains(_sukun)) return MistakeKind.sukun;
    return null;
  }

  /// Kinds to offer first for letter [letter] (from 1) of word [word] of [ayah].
  static List<MistakeKind> suggestions(AyahText ayah, int word, int letter) {
    final letters = QuranText.letters(ayah.words[word - 1]);
    final s = letters[letter - 1];
    final base = s[0];
    final following = letter < letters.length
        ? letters[letter]
        : word < ayah.words.length
            ? QuranText.letters(ayah.words[word]).first
            : null;
    final vowel = vowelOf(s);
    final tanween = s.contains(_tanween);
    final bareNoon = base == 'ن' && vowel == null && !s.contains(_shadda);
    final out = <MistakeKind>{
      if (vowel != null)
        for (final k in MistakeKind.values)
          if (k.isVowel && k != vowel) k,
      if (tanween) MistakeKind.tanween,
      if (s.contains(_shadda)) MistakeKind.noShadda,
      if (s.contains(_shadda) && 'نم'.contains(base)) MistakeKind.ghunna,
    };
    if (s.contains(_smallMeem) && (base == 'ن' || tanween)) {
      out.add(MistakeKind.iqlab);
    } else if (tanween || bareNoon) {
      // A nūn with nothing written on it, and a tanwīn, go by what follows.
      if (following == null) {
        out.addAll([MistakeKind.idgham, MistakeKind.ikhfa]);
      } else if (_idgham.contains(following[0])) {
        out.add(MistakeKind.idgham);
      } else if (_throat.contains(following[0])) {
        out.add(MistakeKind.izhar);
      } else {
        out.add(MistakeKind.ikhfa);
      }
    } else if (vowel == MistakeKind.sukun && 'نم'.contains(base)) {
      out.add(MistakeKind.izhar);
    } else if (base == 'م' && vowel == null) {
      out.addAll([MistakeKind.idgham, MistakeKind.ikhfa]);
    }
    if (vowel == MistakeKind.sukun && _qalqala.contains(base)) out.add(MistakeKind.qalqala);
    if (s.contains(_madda) || s.contains(_smallVowel) || ('اى'.contains(base) && vowel == null)) {
      out.add(MistakeKind.madd);
    }
    if (_heavy.contains(base) || (base == 'ل' && _isAllah(ayah.words[word - 1]))) out.add(MistakeKind.tafkheem);
    if (!s.contains(_smallVowel) && !('اىٱ'.contains(base) && vowel == null)) {
      out.addAll([MistakeKind.letter, MistakeKind.makhraj, MistakeKind.sifa]);
    }
    return out.toList();
  }

  static bool _isAllah(String word) =>
      word.replaceAll(RegExp('[\u064B-\u0653\u0670\u0640]'), '').endsWith('لله');

  static const Map<String, String> _names = {
    'ء': 'الهمزة', 'أ': 'الهمزة', 'إ': 'الهمزة', 'ؤ': 'الهمزة', 'ئ': 'الهمزة', 'ٱ': 'همزة الوصل', //
    'ا': 'الألف', 'ب': 'الباء', 'ة': 'التاء المربوطة', 'ت': 'التاء', 'ث': 'الثاء', 'ج': 'الجيم',
    'ح': 'الحاء', 'خ': 'الخاء', 'د': 'الدال', 'ذ': 'الذال', 'ر': 'الراء', 'ز': 'الزاي', 'س': 'السين',
    'ش': 'الشين', 'ص': 'الصاد', 'ض': 'الضاد', 'ط': 'الطاء', 'ظ': 'الظاء', 'ع': 'العين', 'غ': 'الغين',
    'ف': 'الفاء', 'ق': 'القاف', 'ك': 'الكاف', 'ل': 'اللام', 'م': 'الميم', 'ن': 'النون', 'ه': 'الهاء',
    'و': 'الواو', 'ي': 'الياء', '\u06E5': 'الواو الصغيرة', '\u06E6': 'الياء الصغيرة', _dagger: 'الألف الصغيرة',
  };

  /// «التاء», «همزة الوصل»…: the name of letter [letter] (from 1) of [word].
  static String letterName(String word, int letter) {
    final letters = QuranText.letters(word);
    final s = letters[letter - 1];
    if (s[0] == 'ى') {
      // Tanzil writes the final yāʾ and the alef maqṣūra with one sign.
      final alef = vowelOf(s) == null && letter > 1 && !letters[letter - 2].contains(_kasra);
      return alef ? 'الألف المقصورة' : 'الياء';
    }
    if (s[0] == '\u0640') return s.contains(_dagger) ? _names[_dagger]! : 'الهمزة';
    return _names[s[0]] ?? s;
  }

  /// The kind as offered for a letter: «ضمّة بدل الفتحة».
  static String kindLabel(MistakeKind kind, {String? letter}) {
    final written = letter == null ? null : vowelOf(letter);
    if (!kind.isVowel || written == null || written == kind) return kind.label;
    return '${kind.label} بدل ${written == MistakeKind.sukun ? 'السكون' : 'ال${written.label}'}';
  }

  /// What went wrong, without the word: «التاء: ضمّة بدل الفتحة», «نسيان»,
  /// «جزء منسي (٤ كلمات)». Null [text]: not read yet.
  static String title(Mistake m, QuranText? text) {
    final kind = m.kind;
    final spot = m.spot;
    if (kind == null) return m.note.isEmpty ? 'خطأ' : m.note;
    if (kind == MistakeKind.note) return _onLetter(m, text, m.note);
    if (spot.isPart && kind == MistakeKind.forgot) {
      if (text == null) return 'جزء منسي';
      final words = text.wordsBetween(spot.surahId, spot.ayah, spot.word!, spot.endAyah!, spot.endWord!).length;
      return 'جزء منسي (${ArabicNumbers.formatWordCount(words)})';
    }
    if (spot.word == null && kind == MistakeKind.forgot) return 'آية منسية';
    if (kind == MistakeKind.replaced && m.note.isNotEmpty) return 'قرأتها «${m.note}»';
    return _onLetter(m, text, null);
  }

  static String _onLetter(Mistake m, QuranText? text, String? label) {
    final spot = m.spot;
    final word = spot.letter == null ? null : text?.word(spot.surahId, spot.ayah, spot.word!);
    if (word == null || spot.letter! > QuranText.letterRanges(word).length) return label ?? m.kind!.label;
    return '${letterName(word, spot.letter!)}: '
        '${label ?? kindLabel(m.kind!, letter: QuranText.letters(word)[spot.letter! - 1])}';
  }

  /// The user's words, when [title] does not show them already.
  static String extraNote(Mistake m) =>
      m.kind == null || m.kind == MistakeKind.note || m.kind == MistakeKind.replaced ? '' : m.note;

  /// «البقرة، الآية ٥», «البقرة، الآيات ٥-٦».
  static String place(MistakeSpot spot) {
    final surah = QuranData.getSurahById(spot.surahId).arabicName;
    final from = ArabicNumbers.toArabicDigits(spot.ayah);
    if (spot.lastAyah == spot.ayah) return '$surah، الآية $from';
    return '$surah، الآيات $from-${ArabicNumbers.toArabicDigits(spot.lastAyah)}';
  }

  /// «حدث مرتين», «حدث مرة واحدة، ثم صحيح مرتين».
  static String history(Mistake m) => [
        'حدث ${ArabicNumbers.formatTimes(m.times)}',
        if (m.clean > 0) 'ثم صحيح ${ArabicNumbers.formatTimes(m.clean)}',
      ].join('، ');

  /// The words of a spot to show next to it: the word, the first ones of a
  /// longer part, or the start of the ayah.
  static String snippet(MistakeSpot spot, QuranText text) {
    final all = text.ayah(spot.surahId, spot.ayah).words;
    if (spot.word != null && !spot.isPart) return text.word(spot.surahId, spot.ayah, spot.word!) ?? '';
    final words = spot.isPart
        ? text.wordsBetween(spot.surahId, spot.ayah, spot.word!, spot.endAyah!, spot.endWord!)
        : all;
    return words.length <= 2 ? words.join(' ') : '${words.take(2).join(' ')} …';
  }
}
