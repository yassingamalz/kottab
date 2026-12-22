import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/app_repository.dart';
import 'package:kottab/models/daily_plan.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/user_model.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/statistics_provider.dart';
import 'package:kottab/services/memorization_rules.dart';
import 'package:kottab/services/statistics_service.dart';
import 'package:kottab/utils/date_formatter.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Calendar days are 23 or 25 hours long when the clocks change. Every test
/// walks a whole year, so it catches the change of whatever zone it runs in.
/// CI runs this file with `TZ=Europe/Rome` and `TZ=Africa/Cairo` and sets
/// `EXPECT_DST=1`, which makes a run without a clock change fail instead of
/// passing without having tested anything.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final year = [for (var i = 0; i < 365; i++) DateTime(2026, 1, 1 + i, 9)];

  test('the zone changes its clocks when the run expects it to', () {
    final offsets = {for (final d in year) d.timeZoneOffset};
    if (Platform.environment['EXPECT_DST'] == '1') expect(offsets.length, greaterThan(1));
  });

  test('ten days in a row are a streak of ten on every day of the year', () {
    final wrong = <String>[];
    for (final now in year) {
      final days = {for (var k = 0; k < 10; k++) DateTime(now.year, now.month, now.day - k)};
      final s = StatisticsService.computeStreaks(days, now);
      if (s != (current: 10, longest: 10)) wrong.add('$now: $s');
      // Before the first session of the day the streak still stands.
      final untilYesterday = days.difference({MemorizationRules.dateOnly(now)});
      final y = StatisticsService.computeStreaks(untilYesterday, now);
      if (y != (current: 9, longest: 9)) wrong.add('$now, nothing yet today: $y');
    }
    expect(wrong, isEmpty);
  });

  test('a skipped day still breaks the streak on every day of the year', () {
    for (final now in year) {
      final days = {
        for (final k in [0, 1, 3, 4, 5]) DateTime(now.year, now.month, now.day - k),
      };
      expect(StatisticsService.computeStreaks(days, now), (current: 2, longest: 3), reason: '$now');
    }
  });

  test('relative dates name the right day', () {
    for (final now in year) {
      String at(int offset) =>
          DateFormatter.getRelativeDateString(DateTime(now.year, now.month, now.day + offset), now: now);
      expect([at(-2), at(-1), at(0), at(1), at(2)], ['قبل يومين', 'أمس', 'اليوم', 'غدًا', 'بعد يومين'], reason: '$now');
    }
  });

  test('overdue days are calendar days', () {
    for (final now in year) {
      int overdue(int daysAgo) => PlannedTask(
            sets: [VerseSet.fresh(surahId: 1, startVerse: 1, endVerse: 7)],
            lane: SessionType.oldReview,
            done: false,
            dueDate: DateTime(now.year, now.month, now.day - daysAgo),
          ).overdueDays(MemorizationRules.dateOnly(now));
      expect([overdue(-1), overdue(0), overdue(1), overdue(7)], [0, 0, 1, 7], reason: '$now');
    }
  });

  test('the weekly rings are seven different days with their own progress', () async {
    SharedPreferences.setMockInitialValues({});
    var now = year.first;
    final store = AppStore(repository: AppRepository(), clock: () => now);
    await store.load();
    final stats = StatisticsProvider(store);
    addTearDown(stats.dispose);
    for (now in year) {
      expect(
        [for (final DailyProgress d in stats.lastDays(7)) d.date],
        [for (var k = 6; k >= 0; k--) DateTime(now.year, now.month, now.day - k)],
        reason: '$now',
      );
    }
  });
}
