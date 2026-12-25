import 'package:flutter/foundation.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/data/quran_divisions.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/utils/arabic_numbers.dart';

/// Where new memorization starts and how it goes on.
enum OrderKind {
  /// From Al-Fatiha to An-Nas.
  mushaf,

  /// Al-Baqarah, then the thirtieth juz.
  baqarahThenAmma,

  /// The thirtieth juz.
  ammaFirst,

  /// From one place to the end of the muṣḥaf; what comes before it is last.
  fromPlace,

  /// Surahs the user chose, in the order they gave.
  surahs,
}

/// The order new material is taken in: always a sequence of *every* set of
/// the Quran. What was not chosen follows in muṣḥaf order, so the plan never
/// runs dry, and the ayat of a surah always go up. Only the new lane reads
/// it: states, reviews and sessions know nothing about it.
@immutable
class MemorizationOrder {
  final OrderKind kind;

  /// The thirtieth juz from An-Nas back to An-Nabaʾ, or the other way.
  final bool ammaFromNas;

  /// For [OrderKind.fromPlace].
  final int startSurah;
  final int startAyah;

  /// For [OrderKind.surahs].
  final List<int> surahs;

  /// The surah that was in progress when the user chose this order and wanted
  /// to finish it first.
  final int? finishFirst;

  /// The day this order begins (null = already running), and the order until
  /// then: a day whose new material is recorded keeps its plan.
  final DateTime? startsOn;
  final MemorizationOrder? previous;

  const MemorizationOrder({
    this.kind = OrderKind.mushaf,
    this.ammaFromNas = true,
    this.startSurah = 1,
    this.startAyah = 1,
    this.surahs = const [],
    this.finishFirst,
    this.startsOn,
    this.previous,
  });

  static const mushaf = MemorizationOrder();

  static const int _ammaFirstSurah = 78;
  static const int _lastSurah = 114;

  /// The same choice, scheduled.
  MemorizationOrder scheduled({int? finishFirst, DateTime? startsOn, MemorizationOrder? previous}) =>
      MemorizationOrder(
        kind: kind,
        ammaFromNas: ammaFromNas,
        startSurah: startSurah,
        startAyah: startAyah,
        surahs: surahs,
        finishFirst: finishFirst,
        startsOn: startsOn,
        previous: startsOn == null ? null : previous,
      );

  /// The order [day] is planned with.
  MemorizationOrder on(DateTime day) {
    final from = startsOn;
    if (from == null || previous == null) return this;
    return DateTime(day.year, day.month, day.day).isBefore(from) ? previous! : this;
  }

  /// The choice in words.
  String get label => switch (kind) {
        OrderKind.mushaf => 'ترتيب المصحف',
        OrderKind.baqarahThenAmma => 'البقرة ثم جزء عمّ',
        OrderKind.ammaFirst => 'جزء عمّ أولًا',
        OrderKind.fromPlace => 'من ${placeLabel(startSurah, startAyah)}',
        OrderKind.surahs => surahs.length == 1
            ? 'سورة ${QuranData.getSurahById(surahs.single).arabicName} أولًا'
            : '${ArabicNumbers.formatSurahCount(surahs.length)} اخترتها أولًا',
      };

  /// «سورة الناس», or «سورة البقرة، الآية ٦٨» inside a surah.
  static String placeLabel(int surahId, int ayah) {
    final surah = 'سورة ${QuranData.getSurahById(surahId).arabicName}';
    return ayah <= 1 ? surah : '$surah، الآية ${ArabicNumbers.toArabicDigits(ayah)}';
  }

  bool get isMushaf => kind == OrderKind.mushaf && finishFirst == null;

  List<int> get _amma {
    final up = [for (var s = _ammaFirstSurah; s <= _lastSurah; s++) s];
    return ammaFromNas ? up.reversed.toList() : up;
  }

  /// The surahs the user asked for before the rest of the muṣḥaf; empty when
  /// the order goes through the muṣḥaf from a place.
  List<int> get chosenSurahs => switch (kind) {
        OrderKind.mushaf || OrderKind.fromPlace => const [],
        OrderKind.baqarahThenAmma => [2, ..._amma],
        OrderKind.ammaFirst => _amma,
        OrderKind.surahs => surahs,
      };

  /// Every set of the Quran (without state), in this order.
  List<VerseSet> get _freshSequence {
    final all = QuranData.allSets();
    if (isMushaf) return all;
    final first = [if (finishFirst != null) finishFirst!];
    final List<VerseSet> body;
    if (kind == OrderKind.fromPlace) {
      final start = all.indexWhere((s) => s.surahId == startSurah && s.endVerse >= startAyah);
      body = [...all.sublist(start), ...all.sublist(0, start)];
    } else {
      final chosen = chosenSurahs;
      final inChosen = chosen.toSet();
      body = [
        for (final id in chosen) ...QuranData.setsForSurah(id),
        for (final s in all)
          if (!inChosen.contains(s.surahId)) s,
      ];
    }
    return [
      for (final id in first) ...QuranData.setsForSurah(id),
      for (final s in body)
        if (!first.contains(s.surahId)) s,
    ];
  }

  static MemorizationOrder? _cachedFor;
  static List<String> _cached = const [];

  List<String> get _ids {
    if (_cachedFor != this) {
      _cached = [for (final s in _freshSequence) s.id];
      _cachedFor = this;
    }
    return _cached;
  }

  /// [sets] (muṣḥaf order, with state) in this order.
  List<VerseSet> apply(List<VerseSet> sets) {
    if (isMushaf) return sets;
    final byId = {for (final s in sets) s.id: s};
    return [for (final id in _ids) if (byId[id] != null) byId[id]!];
  }

  /// The quarter a set counts to when a day's portion is measured in quarters
  /// of a ḥizb. Outside muṣḥaf order a surah that holds no whole quarter is
  /// never cut by a marker inside it (Al-ʿAdiyat), it counts to the first.
  int quarterOf(VerseSet set) {
    final rub = QuranDivisions.rubOf(set.surahId, set.startVerse);
    if (isMushaf || kind == OrderKind.fromPlace && set.surahId != finishFirst) return rub;
    final first = QuranDivisions.rubOf(set.surahId, 1);
    final verses = QuranData.getSurahById(set.surahId).verseCount;
    final last = QuranDivisions.rubOf(set.surahId, verses);
    return last == first + 1 && verses <= _shortSurah ? first : rub;
  }

  /// The longest surah that is kept whole although a marker falls inside it.
  static const int _shortSurah = 30;

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        if (!ammaFromNas) 'ammaFromNas': false,
        if (kind == OrderKind.fromPlace) ...{'surah': startSurah, 'ayah': startAyah},
        if (kind == OrderKind.surahs) 'surahs': surahs,
        if (finishFirst != null) 'finishFirst': finishFirst,
        if (startsOn != null) 'startsOn': startsOn!.toIso8601String(),
        if (previous != null) 'previous': previous!.toJson(),
      };

  /// Anything missing or unreadable is muṣḥaf order: data from before this
  /// setting plans as it always did.
  factory MemorizationOrder.fromJson(Object? json) {
    if (json is! Map) return mushaf;
    final kind = OrderKind.values.where((k) => k.name == json['kind']).firstOrNull;
    if (kind == null) return mushaf;
    bool surah(Object? id) => id is int && QuranData.isValidSurahId(id);

    var startSurah = 1, startAyah = 1;
    if (kind == OrderKind.fromPlace) {
      final (s, a) = (json['surah'], json['ayah']);
      if (!surah(s)) return mushaf;
      startSurah = s as int;
      startAyah = a is int ? a.clamp(1, QuranData.getSurahById(startSurah).verseCount) : 1;
    }
    final list = json['surahs'];
    final surahs = {if (list is List) for (final id in list) if (surah(id)) id as int}.toList();
    if (kind == OrderKind.surahs && surahs.isEmpty) return mushaf;

    final date = json['startsOn'];
    final startsOn = date is String ? DateTime.tryParse(date) : null;
    return MemorizationOrder(
      kind: kind,
      ammaFromNas: json['ammaFromNas'] != false,
      startSurah: startSurah,
      startAyah: startAyah,
      surahs: kind == OrderKind.surahs ? List.unmodifiable(surahs) : const [],
      finishFirst: surah(json['finishFirst']) ? json['finishFirst'] as int : null,
      startsOn: startsOn,
      previous: startsOn != null && json['previous'] is Map
          ? MemorizationOrder.fromJson({...json['previous'] as Map}..remove('previous')..remove('startsOn'))
          : null,
    );
  }

  /// The same choice, however it is scheduled.
  bool sameChoice(MemorizationOrder o) =>
      kind == o.kind &&
      (kind != OrderKind.ammaFirst && kind != OrderKind.baqarahThenAmma || ammaFromNas == o.ammaFromNas) &&
      (kind != OrderKind.fromPlace || startSurah == o.startSurah && startAyah == o.startAyah) &&
      (kind != OrderKind.surahs || listEquals(surahs, o.surahs));

  @override
  bool operator ==(Object other) =>
      other is MemorizationOrder &&
      sameChoice(other) &&
      finishFirst == other.finishFirst &&
      startsOn == other.startsOn &&
      previous == other.previous;

  @override
  int get hashCode => Object.hash(kind, ammaFromNas, startSurah, startAyah, Object.hashAll(surahs), finishFirst, startsOn);
}
