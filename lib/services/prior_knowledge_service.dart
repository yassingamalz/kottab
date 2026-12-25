import 'package:kottab/data/quran_data.dart';
import 'package:kottab/data/quran_divisions.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/prior_knowledge.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/services/memorization_rules.dart';

/// Outcome of applying the wizard's answers to the sets.
class PriorKnowledgeResult {
  /// Every set of the Quran in mushaf order, with the new state applied.
  final List<VerseSet> sets;

  /// The first set the new lane will take (null when the whole Quran is
  /// known).
  final VerseSet? startingSet;

  /// Ids seeded into the rolling window (the known tail before the start).
  final List<String> windowSeedIds;

  /// The first pass over the old lane: ayat scheduled by this call, and the
  /// days they are spread over (0 when there is nothing to spread).
  final int firstPassVerses;
  final int firstPassDays;

  /// Ayat of old review an average day of the first pass brings.
  int get firstPassDailyVerses =>
      firstPassDays == 0 ? 0 : (firstPassVerses / firstPassDays).ceil();

  const PriorKnowledgeResult({
    required this.sets,
    required this.startingSet,
    required this.windowSeedIds,
    this.firstPassVerses = 0,
    this.firstPassDays = 0,
  });
}

/// Pure rules for prior knowledge: which sets an answer covers, how they
/// enter the engine, and what happens when the answers are corrected.
class PriorKnowledgeService {
  PriorKnowledgeService._();

  /// SM-2 seed for material the user already knows well: the first old
  /// review pushes the next one to the 60-day cap instead of ramping up
  /// from the short cycle.
  static const int seededRepetitions = 1;
  static const int seededIntervalDays = 30;

  /// «Up to ayah N» snapped down to the last whole set: Al-Baqarah 205 →
  /// 200; 0 when not even the first set is covered.
  static int snapDown(int surahId, int upTo) {
    var last = 0;
    for (final s in QuranData.setsForSurah(surahId)) {
      if (s.endVerse <= upTo) last = s.endVerse;
    }
    return last;
  }

  /// Ids of the sets covered by the answers (whole sets only).
  static Set<String> knownSetIds(Map<int, int> knownUpTo) {
    final ids = <String>{};
    knownUpTo.forEach((surahId, upTo) {
      if (!QuranData.isValidSurahId(surahId)) return;
      for (final s in QuranData.setsForSurah(surahId)) {
        if (s.endVerse <= upTo) ids.add(s.id);
      }
    });
    return ids;
  }

  /// Ayat covered by the answers (whole sets only).
  static int knownVerseCount(Map<int, int> knownUpTo) {
    var total = 0;
    for (final id in knownSetIds(knownUpTo)) {
      total += QuranData.findSet(id)!.verseCount;
    }
    return total;
  }

  /// Applies the answers to [allSets] (mushaf order, with state):
  ///
  /// * a known set that is not memorized yet becomes memorized with the
  ///   `priorKnowledge` marker (a set the app already graduated is left as
  ///   it is, and so is a set forgotten since then, in a surah whose answer
  ///   is the same as in [previousKnownUpTo]);
  /// * a set carrying the marker that is no longer known goes back to what it
  ///   was before it was marked: its progress in the app, else *not started*;
  /// * the review group before the starting point — the last
  ///   `reviewWindowVerses` ayat, or the last `reviewWindowRubs` quarters —
  ///   is seeded into the rolling window (started "yesterday", newest
  ///   closest to the start) so day one repeats it as recent reviews;
  /// * every other prior set is scheduled into the old lane, spread one
  ///   review group a day from tomorrow — or evenly over [firstPassDays]
  ///   when the user chose how long the first pass takes — with a
  ///   well-known SM-2 seed.
  ///
  /// Re-running the wizard keeps the schedule of prior sets that were
  /// already scheduled, unless [respread] asks to schedule again those that
  /// were never reviewed (the user changed the length of the first pass). A
  /// review already recorded today stays done, and a starting point inside
  /// one of the [decidedSurahs] seeds no window: that surah was reached in the
  /// app and the user already answered how to go on.
  static PriorKnowledgeResult apply({
    required List<VerseSet> allSets,
    required Map<int, int> knownUpTo,
    required AppSettings settings,
    required DateTime now,
    int? firstPassDays,
    bool respread = false,
    Set<int> decidedSurahs = const {},
    Map<int, int> previousKnownUpTo = const {},
  }) {
    final known = knownSetIds(knownUpTo);
    final today = MemorizationRules.dateOnly(now);
    final yesterday = MemorizationRules.addDays(today, -1);

    // 1. Statuses.
    final sets = <VerseSet>[
      for (final s in allSets)
        if (known.contains(s.id))
          s.isMemorized || (s.isStarted && previousKnownUpTo[s.surahId] == knownUpTo[s.surahId])
              ? s
              : s.copyWith(
                  status: MemorizationStatus.memorized,
                  priorKnowledge: true,
                  beforePrior: !s.priorKnowledge && s.isStarted ? s : null,
                  memorizedAt: now,
                  successStreak: MemorizationRules.reviewsToGraduate,
                  easinessFactor: MemorizationRules.initialEasiness,
                  repetitionCount: seededRepetitions,
                  intervalDays: seededIntervalDays,
                  clearNextReviewAt: true,
                )
        else if (s.priorKnowledge)
          s.beforePrior ?? s.reset()
        else
          s,
    ];

    // 2. Starting point, in the order new material is taken.
    final sequence = settings.newOrder.on(today).apply(sets);
    final startIndex = sequence.indexWhere((s) => !s.isStarted);
    final indexOf = {for (var i = 0; i < sets.length; i++) sets[i].id: i};

    // 3. Window seed: walk back over the contiguous prior tail until the
    // review group is full.
    final seedIndexes = <int>[];
    if (startIndex > 0 && !decidedSurahs.contains(sequence[startIndex].surahId)) {
      final counter = _ReviewGroups(settings);
      for (var i = startIndex - 1; i >= 0; i--) {
        final s = sequence[i];
        if (!(s.priorKnowledge && s.isMemorized) || counter.isFullBefore(s)) break;
        seedIndexes.add(indexOf[s.id]!);
        counter.add(s);
      }
    }
    for (var k = 0; k < seedIndexes.length; k++) {
      final i = seedIndexes[k];
      // k == 0 is the set right before the start: the newest of the seeds.
      final at = yesterday.add(Duration(hours: 12, minutes: -k));
      sets[i] = sets[i].copyWith(
        startedAt: at,
        lastReviewAt: MemorizationRules.isSameDay(sets[i].lastReviewAt, today) ? null : at,
        repetitionCount: 0,
        intervalDays: 0,
        clearNextReviewAt: true,
      );
    }

    // 4. Spread the rest of the prior material over the old lane, one
    // review group a day.
    final seeded = seedIndexes.toSet();
    final spread = _ReviewGroups(settings);
    final toSpread = [
      for (var i = 0; i < sets.length; i++)
        if (sets[i].priorKnowledge && sets[i].isMemorized && !seeded.contains(i))
          if (sets[i].nextReviewAt == null ||
              !sets[i].nextReviewAt!.isAfter(today) ||
              (respread && sets[i].sessionCount == 0))
            i,
    ];
    final spreadVerses = toSpread.fold<int>(0, (sum, i) => sum + sets[i].verseCount);
    var versesBefore = 0;
    var lastDay = 0;
    for (final i in toSpread) {
      final s = sets[i];
      final dayOffset = 1 +
          (firstPassDays == null
              ? spread.groupsFilledBefore(s)
              : versesBefore * firstPassDays ~/ spreadVerses);
      versesBefore += s.verseCount;
      lastDay = dayOffset;
      sets[i] = s.copyWith(
        nextReviewAt: MemorizationRules.addDays(today, dayOffset),
        repetitionCount: seededRepetitions,
        intervalDays: seededIntervalDays,
      );
      spread.add(s);
    }

    return PriorKnowledgeResult(
      sets: sets,
      startingSet: startIndex < 0 ? null : sequence[startIndex],
      windowSeedIds: [for (final i in seedIndexes) sets[i].id],
      firstPassVerses: spreadVerses,
      firstPassDays: lastDay,
    );
  }

  /// Prior-flagged sets of [surahId] in mushaf order — what «راجع ما تحفظه
  /// أولًا» queues.
  static List<String> repeatQueueFor(int surahId, List<VerseSet> allSets) => [
        for (final s in allSets)
          if (s.surahId == surahId && s.priorKnowledge && s.isMemorized) s.id,
      ];

  /// The surahs whose answer to the reach prompt still stands: their known
  /// range did not change.
  static Set<int> decidedSurahs({
    required Map<int, ReachDecision> decisions,
    required Map<int, int> previousKnownUpTo,
    required Map<int, int> knownUpTo,
  }) => {
        for (final e in decisions.entries)
          if (e.value != ReachDecision.windowSeed &&
              knownUpTo.containsKey(e.key) &&
              previousKnownUpTo[e.key] == knownUpTo[e.key])
            e.key,
      };

  /// Reach decisions after the answers changed: a surah whose known range
  /// changed is asked again; the starting surah is not asked.
  static Map<int, ReachDecision> reconcileDecisions({
    required Map<int, ReachDecision> previous,
    required Map<int, int> previousKnownUpTo,
    required Map<int, int> knownUpTo,
    required int? startingSurahId,
  }) {
    final decided = decidedSurahs(
        decisions: previous, previousKnownUpTo: previousKnownUpTo, knownUpTo: knownUpTo);
    return {
      for (final surah in decided) surah: previous[surah]!,
      if (startingSurahId != null &&
          knownUpTo.containsKey(startingSurahId) &&
          !decided.contains(startingSurahId))
        startingSurahId: ReachDecision.windowSeed,
    };
  }
}

/// Counts review groups over a sequence of sets in the pace unit: ayat
/// (`reviewWindowVerses` per group) or distinct rubʿ (`reviewWindowRubs`
/// per group).
class _ReviewGroups {
  _ReviewGroups(this.settings);

  final AppSettings settings;
  int _verses = 0;
  final List<int> _rubs = [];

  int _rubOf(VerseSet s) => QuranDivisions.rubOf(s.surahId, s.startVerse);

  /// Whole groups completed by the sets added so far, given that [next]
  /// is the set about to be added (a set of an already counted rubʿ stays
  /// in its group).
  int groupsFilledBefore(VerseSet next) {
    switch (settings.paceUnit) {
      case PaceUnit.ayat:
        return _verses ~/ settings.reviewWindowVerses;
      case PaceUnit.rub:
        final index = _rubs.indexOf(_rubOf(next));
        return (index < 0 ? _rubs.length : index) ~/ settings.reviewWindowRubs;
    }
  }

  /// True when the first group is already full and [next] would open a
  /// new one.
  bool isFullBefore(VerseSet next) => groupsFilledBefore(next) >= 1;

  void add(VerseSet s) {
    _verses += s.verseCount;
    final r = _rubOf(s);
    if (!_rubs.contains(r)) _rubs.add(r);
  }
}
