import 'package:kottab/services/memorization_rules.dart';

/// The families of mistakes, in the order the list shows them.
enum MistakeGroup {
  hifz('الحفظ'),
  tashkeel('الحروف والتشكيل'),
  tajweed('التجويد'),
  waqf('الوقف');

  final String label;
  const MistakeGroup(this.label);
}

/// What can go wrong. Stored by name: never rename one.
enum MistakeKind {
  forgot(MistakeGroup.hifz, 'نسيان'),
  hesitated(MistakeGroup.hifz, 'تردد'),
  replaced(MistakeGroup.hifz, 'كلمة بدل كلمة'),
  similar(MistakeGroup.hifz, 'متشابهات'),
  prompted(MistakeGroup.hifz, 'احتجت إلى تلقين'),
  added(MistakeGroup.hifz, 'زيادة'),
  dropped(MistakeGroup.hifz, 'إسقاط'),
  swapped(MistakeGroup.hifz, 'تقديم وتأخير'),
  letter(MistakeGroup.tashkeel, 'حرف بدل حرف'),
  fatha(MistakeGroup.tashkeel, 'فتحة'),
  damma(MistakeGroup.tashkeel, 'ضمّة'),
  kasra(MistakeGroup.tashkeel, 'كسرة'),
  sukun(MistakeGroup.tashkeel, 'سكون'),
  noShadda(MistakeGroup.tashkeel, 'ترك الشدّة'),
  extraShadda(MistakeGroup.tashkeel, 'زيادة شدّة'),
  tanween(MistakeGroup.tashkeel, 'التنوين'),
  makhraj(MistakeGroup.tajweed, 'المخرج'),
  sifa(MistakeGroup.tajweed, 'الصفة'),
  izhar(MistakeGroup.tajweed, 'الإظهار'),
  idgham(MistakeGroup.tajweed, 'الإدغام'),
  ikhfa(MistakeGroup.tajweed, 'الإخفاء'),
  iqlab(MistakeGroup.tajweed, 'الإقلاب'),
  ghunna(MistakeGroup.tajweed, 'الغنّة'),
  madd(MistakeGroup.tajweed, 'المدّ'),
  qalqala(MistakeGroup.tajweed, 'القلقلة'),
  tafkheem(MistakeGroup.tajweed, 'التفخيم والترقيق'),
  waqf(MistakeGroup.waqf, 'الوقف'),
  ibtida(MistakeGroup.waqf, 'الابتداء'),

  /// Only the user's own words.
  note(null, 'ملاحظة');

  /// Null for [note].
  final MistakeGroup? group;
  final String label;
  const MistakeKind(this.group, this.label);

  bool get isVowel => this == fatha || this == damma || this == kasra || this == sukun;

  static MistakeKind? fromName(String name) {
    for (final k in values) {
      if (k.name == name) return k;
    }
    return null;
  }
}

/// Where a mistake is, in muṣḥaf coordinates (everything counts from 1): a
/// whole ayah, a word, a letter of it, or a part from one word to another.
class MistakeSpot {
  final int surahId;
  final int ayah;

  /// Null: the whole ayah.
  final int? word;

  /// Null: the whole word.
  final int? letter;

  /// The last word of a part; null when this is not one.
  final int? endAyah;
  final int? endWord;

  const MistakeSpot(this.surahId, this.ayah, [this.word, this.letter])
      : endAyah = null,
        endWord = null;

  const MistakeSpot._part(this.surahId, this.ayah, this.word, this.endAyah, this.endWord) : letter = null;

  /// The part between two words, whichever was named first.
  factory MistakeSpot.part(int surahId, (int, int) from, (int, int) to) {
    final reversed = to.$1 < from.$1 || (to.$1 == from.$1 && to.$2 < from.$2);
    final (a, b) = reversed ? (to, from) : (from, to);
    return MistakeSpot._part(surahId, a.$1, a.$2, b.$1, b.$2);
  }

  bool get isPart => endAyah != null;
  int get lastAyah => endAyah ?? ayah;

  bool coversWord(int a, int w) {
    if (!isPart) return a == ayah && (word == null || w == word);
    return (a > ayah || (a == ayah && w >= word!)) && (a < endAyah! || (a == endAyah! && w <= endWord!));
  }

  @override
  bool operator ==(Object other) =>
      other is MistakeSpot &&
      other.surahId == surahId &&
      other.ayah == ayah &&
      other.word == word &&
      other.letter == letter &&
      other.endAyah == endAyah &&
      other.endWord == endWord;

  @override
  int get hashCode => Object.hash(surahId, ayah, word, letter, endAyah, endWord);
}

/// Where a mistake stands (docs/07 § 7.8). Computed from the history, never stored.
enum MistakeState {
  /// Happened on one day, not yet read correctly since.
  fresh('جديد'),

  /// Happened on two or more days, not yet read correctly since the last.
  repeating('يتكرر'),

  /// Read correctly since, but not often enough.
  improving('يتحسن'),
  corrected('صُحِّح');

  final String label;
  const MistakeState(this.label);
}

/// One mistake: a place and a kind, with what happened to it day by day.
/// Two kinds on one letter are two mistakes, each with its own life.
class Mistake {
  final MistakeSpot spot;

  /// Name of the [MistakeKind]; one written by a newer version is kept.
  final String code;

  /// The user's words; for [MistakeKind.replaced], what was said instead.
  final String note;

  /// Day → true: it happened again, false: read correctly. One entry a day,
  /// in order.
  final Map<DateTime, bool> history;

  const Mistake({required this.spot, required this.code, this.note = '', required this.history});

  /// Correct repetitions, each on another day, that close a mistake.
  static const int repetitionsToCorrect = 3;

  MistakeKind? get kind => MistakeKind.fromName(code);
  bool isAt(MistakeSpot s, MistakeKind k) => spot == s && code == k.name;

  int get times => history.values.where((again) => again).length;
  DateTime get lastDay => history.keys.last;

  /// Correct repetitions since it last happened.
  int get clean => history.values.toList().reversed.takeWhile((again) => !again).length;

  MistakeState get state {
    if (clean >= repetitionsToCorrect) return MistakeState.corrected;
    if (clean > 0) return MistakeState.improving;
    return times > 1 ? MistakeState.repeating : MistakeState.fresh;
  }

  bool get isOpen => state != MistakeState.corrected;

  /// What was said about it on [day]: true again, false correct, null nothing.
  bool? on(DateTime day) => history[MemorizationRules.dateOnly(day)];

  /// It as it stood at the end of the day before [day]; null when it did not
  /// exist yet.
  Mistake? before(DateTime day) {
    final d = MemorizationRules.dateOnly(day);
    final earlier = {for (final e in history.entries) if (e.key.isBefore(d)) e.key: e.value};
    return earlier.isEmpty ? null : copyWith(history: earlier);
  }

  /// An earlier mistake that was still open when [day] began: the one to ask
  /// about on that day.
  bool isDueOn(DateTime day) => before(day)?.isOpen ?? false;

  /// With [again] as the entry of [day] (null takes the entry out). Null when
  /// it never happened then.
  Mistake? withEntry(DateTime day, bool? again) {
    final d = MemorizationRules.dateOnly(day);
    final days = {...history.keys, d}.toList()..sort();
    final next = {
      for (final x in days)
        if (x != d) x: history[x]! else if (again != null) x: again,
    };
    return next.containsValue(true) ? copyWith(history: next) : null;
  }

  Mistake copyWith({String? note, Map<DateTime, bool>? history}) =>
      Mistake(spot: spot, code: code, note: note ?? this.note, history: history ?? this.history);

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() => {
        'surah': spot.surahId,
        'ayah': spot.ayah,
        if (spot.word != null) 'word': spot.word,
        if (spot.letter != null) 'letter': spot.letter,
        if (spot.isPart) 'endAyah': spot.endAyah,
        if (spot.isPart) 'endWord': spot.endWord,
        'kind': code,
        if (note.isNotEmpty) 'note': note,
        // "2026-09-13x": it happened; "2026-09-14v": read correctly.
        'history': [for (final e in history.entries) '${_day(e.key)}${e.value ? 'x' : 'v'}'],
      };

  factory Mistake.fromJson(Map<String, dynamic> json) {
    final (surah, ayah, word) = (json['surah'] as int, json['ayah'] as int, json['word'] as int?);
    final entries = [
      for (final e in (json['history'] as List).cast<String>())
        MapEntry(MemorizationRules.dateOnly(DateTime.parse(e.substring(0, 10))), switch (e.substring(10)) {
          'x' => true,
          'v' => false,
          _ => throw FormatException('Unknown entry', e),
        }),
    ]..sort((a, b) => a.key.compareTo(b.key));
    final mistake = Mistake(
      spot: json['endAyah'] == null
          ? MistakeSpot(surah, ayah, word, json['letter'] as int?)
          : MistakeSpot.part(surah, (ayah, word!), (json['endAyah'] as int, json['endWord'] as int)),
      code: json['kind'] as String,
      note: json['note'] as String? ?? '',
      history: Map.fromEntries(entries),
    );
    if (mistake.times == 0) throw const FormatException('A mistake that never happened');
    return mistake;
  }
}
