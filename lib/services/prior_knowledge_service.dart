import 'package:kottab/data/quran_data.dart';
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

  const PriorKnowledgeResult({
    required this.sets,
    required this.startingSet,
    required this.windowSeedIds,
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
  ///   it is);
  /// * a set carrying the marker that is no longer known goes back to *not
  ///   started* — the user's correction wins;
  /// * the last `reviewWindowVerses` ayat before the starting point are
  ///   seeded into the rolling window (started "yesterday", newest closest
  ///   to the start) so day one repeats them as recent reviews;
  /// * every other prior set is scheduled into the old lane, spread at the
  ///   review-window pace from tomorrow, with a well-known SM-2 seed.
  ///
  /// Re-running the wizard keeps the schedule of prior sets that were
  /// already scheduled.
  static PriorKnowledgeResult apply({
    required List<VerseSet> allSets,
    required Map<int, int> knownUpTo,
    required AppSettings settings,
    required DateTime now,
  }) {
    final known = knownSetIds(knownUpTo);
    final today = MemorizationRules.dateOnly(now);
    final yesterday = MemorizationRules.addDays(today, -1);

    // 1. Statuses.
    final sets = <VerseSet>[
      for (final s in allSets)
        if (known.contains(s.id))
          s.isMemorized
              ? s
              : s.copyWith(
                  status: MemorizationStatus.memorized,
                  priorKnowledge: true,
                  memorizedAt: now,
                  successStreak: MemorizationRules.reviewsToGraduate,
                  easinessFactor: MemorizationRules.initialEasiness,
                  repetitionCount: seededRepetitions,
                  intervalDays: seededIntervalDays,
                  clearNextReviewAt: true,
                )
        else if (s.priorKnowledge)
          s.reset()
        else
          s,
    ];

    // 2. Starting point.
    final startIndex = sets.indexWhere((s) => !s.isStarted);

    // 3. Window seed: walk back over the contiguous prior tail.
    final seedIndexes = <int>[];
    if (startIndex > 0) {
      var verses = 0;
      for (var i = startIndex - 1; i >= 0 && verses < settings.reviewWindowVerses; i--) {
        final s = sets[i];
        if (!(s.priorKnowledge && s.isMemorized)) break;
        seedIndexes.add(i);
        verses += s.verseCount;
      }
    }
    for (var k = 0; k < seedIndexes.length; k++) {
      final i = seedIndexes[k];
      // k == 0 is the set right before the start: the newest of the seeds.
      final at = yesterday.add(Duration(hours: 12, minutes: -k));
      sets[i] = sets[i].copyWith(
        startedAt: at,
        lastReviewAt: at,
        repetitionCount: 0,
        intervalDays: 0,
        clearNextReviewAt: true,
      );
    }

    // 4. Spread the rest of the prior material over the old lane.
    final seeded = seedIndexes.toSet();
    var cumulative = 0;
    for (var i = 0; i < sets.length; i++) {
      final s = sets[i];
      if (!s.priorKnowledge || !s.isMemorized || seeded.contains(i)) continue;
      if (s.nextReviewAt != null && s.nextReviewAt!.isAfter(today)) continue;
      final dayOffset = 1 + cumulative ~/ settings.reviewWindowVerses;
      sets[i] = s.copyWith(
        nextReviewAt: MemorizationRules.addDays(today, dayOffset),
        repetitionCount: seededRepetitions,
        intervalDays: seededIntervalDays,
      );
      cumulative += s.verseCount;
    }

    return PriorKnowledgeResult(
      sets: sets,
      startingSet: startIndex < 0 ? null : sets[startIndex],
      windowSeedIds: [for (final i in seedIndexes) sets[i].id],
    );
  }

  /// Prior-flagged sets of [surahId] in mushaf order — what «راجع ما تحفظه
  /// أولًا» queues.
  static List<String> repeatQueueFor(int surahId, List<VerseSet> allSets) => [
        for (final s in allSets)
          if (s.surahId == surahId && s.priorKnowledge && s.isMemorized) s.id,
      ];

  /// Reach decisions after the answers changed: a surah whose known range
  /// changed is asked again; the starting surah is never asked.
  static Map<int, ReachDecision> reconcileDecisions({
    required Map<int, ReachDecision> previous,
    required Map<int, int> previousKnownUpTo,
    required Map<int, int> knownUpTo,
    required int? startingSurahId,
  }) {
    final next = <int, ReachDecision>{};
    for (final surah in knownUpTo.keys) {
      if (surah == startingSurahId) {
        next[surah] = ReachDecision.windowSeed;
        continue;
      }
      final unchanged = previousKnownUpTo[surah] == knownUpTo[surah];
      final kept = previous[surah];
      if (unchanged && kept != null && kept != ReachDecision.windowSeed) next[surah] = kept;
    }
    return next;
  }
}
