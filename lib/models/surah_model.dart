import 'package:kottab/models/verse_set_model.dart';

/// A surah (chapter) with its verse sets and their current state.
class Surah {
  final int id;
  final String name;
  final String arabicName;
  final int verseCount;
  final List<VerseSet> verseSets;

  const Surah({
    required this.id,
    required this.name,
    required this.arabicName,
    required this.verseCount,
    this.verseSets = const [],
  });

  /// Ayat in memorized sets.
  int get memorizedVerseCount => verseSets
      .where((s) => s.status == MemorizationStatus.memorized)
      .fold(0, (sum, s) => sum + s.verseCount);

  /// Ayat in sets that are started but not yet memorized.
  int get inProgressVerseCount => verseSets
      .where((s) => s.status == MemorizationStatus.inProgress)
      .fold(0, (sum, s) => sum + s.verseCount);

  bool get isMemorized =>
      verseSets.isNotEmpty && verseSets.every((s) => s.isMemorized);

  bool get isStarted => verseSets.any((s) => s.isStarted);

  /// Fraction of the surah that is fully memorized.
  double get memorizedPercentage =>
      verseCount == 0 ? 0.0 : memorizedVerseCount / verseCount;

  /// Fraction including partial credit for in-progress sets.
  double progressPercentage(int reviewsToGraduate) {
    if (verseCount == 0) return 0.0;
    double verses = 0;
    for (final s in verseSets) {
      verses += s.verseCount * s.progress(reviewsToGraduate);
    }
    return (verses / verseCount).clamp(0.0, 1.0);
  }

  Surah copyWith({List<VerseSet>? verseSets}) {
    return Surah(
      id: id,
      name: name,
      arabicName: arabicName,
      verseCount: verseCount,
      verseSets: verseSets ?? this.verseSets,
    );
  }
}
