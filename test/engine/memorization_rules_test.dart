import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/services/memorization_rules.dart';

void main() {
  final day1 = DateTime(2026, 9, 1, 10);
  VerseSet fresh() => VerseSet.fresh(surahId: 2, startVerse: 1, endVerse: 10);

  VerseSet review(VerseSet s, double q, {bool old = false, int day = 2}) =>
      MemorizationRules.applySession(
        s,
        at: DateTime(2026, 9, day, 10),
        quality: q,
        asOldReview: old,
        oldReviewCycleDays: 5,
      );

  group('first session', () {
    test('starts the set without counting toward graduation', () {
      final s = MemorizationRules.applySession(fresh(),
          at: day1, quality: 1.0, asOldReview: false, oldReviewCycleDays: 5);
      expect(s.status, MemorizationStatus.inProgress);
      expect(s.startedAt, day1);
      expect(s.successStreak, 0);
      expect(s.sessionCount, 1);
      expect(s.reviewCount, 0);
      expect(s.nextReviewAt, isNull);
      expect(s.progress(MemorizationRules.reviewsToGraduate), 0.0);
    });

    test('a poor first session still starts the set', () {
      final s = MemorizationRules.applySession(fresh(),
          at: day1, quality: 0.2, asOldReview: false, oldReviewCycleDays: 5);
      expect(s.status, MemorizationStatus.inProgress);
    });
  });

  group('graduation', () {
    test('three consecutive good reviews → memorized', () {
      var s = review(fresh(), 0.9, day: 1);
      s = review(s, 0.7, day: 2);
      expect(s.status, MemorizationStatus.inProgress);
      expect(s.progress(3), closeTo(1 / 3, 0.001));
      s = review(s, 0.8, day: 3);
      expect(s.progress(3), closeTo(2 / 3, 0.001));
      s = review(s, 1.0, day: 4);
      expect(s.status, MemorizationStatus.memorized);
      expect(s.memorizedAt, DateTime(2026, 9, 4, 10));
      expect(s.progress(3), 1.0);
    });

    test('a failed review resets the streak', () {
      var s = review(fresh(), 0.9, day: 1);
      s = review(s, 0.8, day: 2);
      s = review(s, 0.8, day: 3);
      s = review(s, 0.4, day: 4);
      expect(s.successStreak, 0);
      expect(s.status, MemorizationStatus.inProgress);
      s = review(s, 0.8, day: 5);
      s = review(s, 0.8, day: 6);
      expect(s.status, MemorizationStatus.inProgress);
      s = review(s, 0.8, day: 7);
      expect(s.status, MemorizationStatus.memorized);
    });

    test('a neutral review (0.5–0.69) neither counts nor resets', () {
      var s = review(fresh(), 0.9, day: 1);
      s = review(s, 0.8, day: 2);
      s = review(s, 0.6, day: 3);
      expect(s.successStreak, 1);
    });

    test('a memorized set that fails lapses back to in progress', () {
      var s = review(fresh(), 0.9, day: 1);
      for (var d = 2; d <= 4; d++) {
        s = review(s, 0.9, day: d);
      }
      expect(s.isMemorized, isTrue);
      s = review(s, 0.3, day: 10, old: true);
      expect(s.status, MemorizationStatus.inProgress);
      expect(s.memorizedAt, isNull);
      expect(s.successStreak, 0);
      expect(s.intervalDays, 1, reason: 'lapsed old set is seen again tomorrow');
    });
  });

  group('SM-2 (old lane only)', () {
    test('recent-lane reviews do not schedule anything', () {
      var s = review(fresh(), 0.9, day: 1);
      s = review(s, 0.9, day: 2);
      expect(s.nextReviewAt, isNull);
      expect(s.repetitionCount, 0);
    });

    test('first old review uses the cycle, then grows by EF, capped', () {
      var s = review(fresh(), 0.9, day: 1);
      s = review(s, 0.8, day: 10, old: true);
      expect(s.intervalDays, 5);
      expect(s.nextReviewAt, DateTime(2026, 9, 15));
      expect(s.repetitionCount, 1);
      final ef1 = s.easinessFactor; // grade 4 → EF unchanged (2.5)
      expect(ef1, closeTo(2.5, 0.001));
      s = review(s, 1.0, day: 15, old: true);
      expect(s.intervalDays, 13); // ceil(5 × 2.5)
      expect(s.easinessFactor, closeTo(2.6, 0.001));
      s = review(s, 1.0, day: 28, old: true);
      expect(s.intervalDays, 34); // ceil(13 × 2.6)
      s = review(s, 1.0, day: 30, old: true);
      expect(s.intervalDays, MemorizationRules.maxIntervalDays);
    });

    test('a failed old review resets to one day and lowers EF', () {
      var s = review(fresh(), 0.9, day: 1);
      s = review(s, 0.8, day: 10, old: true);
      s = review(s, 0.2, day: 15, old: true);
      expect(s.intervalDays, 1);
      expect(s.repetitionCount, 0);
      expect(s.easinessFactor, lessThan(2.5));
      s = review(s, 0.8, day: 16, old: true);
      expect(s.intervalDays, 5, reason: 'restarts from the cycle');
    });

    test('EF never drops below 1.3', () {
      var s = review(fresh(), 0.9, day: 1);
      for (var d = 2; d < 20; d++) {
        s = review(s, 0.0, day: d, old: true);
      }
      expect(s.easinessFactor, MemorizationRules.minEasiness);
    });
  });

  test('dueDate falls back to last session + cycle when unscheduled', () {
    final s = review(fresh(), 0.9, day: 1);
    expect(MemorizationRules.dueDate(s, 5), DateTime(2026, 9, 6));
  });

  test('JSON round trip preserves every field', () {
    var s = review(fresh(), 0.9, day: 1);
    s = review(s, 0.8, day: 10, old: true);
    final r = VerseSet.fromJson(s.toJson());
    expect(r.toJson(), s.toJson());
  });
}
