import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/config/lane_styles.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/screens/main_screen.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/widgets/home/hero_section.dart';
import 'package:kottab/widgets/home/today_focus.dart';
import 'package:kottab/widgets/schedule/day_schedule.dart';
import 'package:kottab/widgets/surahs/verse_set_card.dart';

import '../support/app_harness.dart';
import '../support/walkthrough.dart';

/// The eight-day phone walkthrough, replayed through the real UI: install,
/// then every morning check the plan the home screen shows, record every
/// task through the modal, and check what the screen shows afterwards —
/// lanes and colours, done marks, the congratulation, tomorrow's preview,
/// streak, statistics and achievements. Odd days come back from the
/// background, even days cold-start the app, so persistence and the
/// day-change refresh are both exercised.
void main() {
  String surahRange(String setId) {
    final set = QuranData.findSet(setId)!;
    return '${QuranData.getSurahById(set.surahId).arabicName} '
        '${ArabicNumbers.toArabicDigits(set.startVerse)}-${ArabicNumbers.toArabicDigits(set.endVerse)}';
  }

  SessionType laneOf(ExpectedDay day, String id) => day.newSets.contains(id)
      ? SessionType.newMemorization
      : day.recent.contains(id)
          ? SessionType.recentReview
          : SessionType.oldReview;

  Color laneIconColor(WidgetTester tester, AppHarness h, String setId) {
    final icon = find.descendant(of: h.taskCard(setId), matching: find.byType(Icon)).first;
    return tester.widget<Icon>(icon).color!;
  }

  /// The plan exactly as the home screen renders it: ids, lanes, done marks.
  void expectPlanOnScreen(WidgetTester tester, AppHarness h, ExpectedDay day, {required Set<String> done}) {
    final cards = h.taskCards();
    expect(cards.map((c) => c.task.set.id), day.all, reason: '${day.label}: cards in lane order');
    for (final card in cards) {
      final id = card.task.set.id;
      final lane = laneOf(day, id);
      expect(card.task.lane, lane, reason: '${day.label}: lane of $id');
      expect(card.task.done, done.contains(id), reason: '${day.label}: done mark of $id');
      expect(laneIconColor(tester, h, id), lane.color, reason: '${day.label}: icon colour of $id');
      expect(find.descendant(of: h.taskCard(id), matching: find.text(surahRange(id))), findsOneWidget);
      expect(
        find.descendant(
          of: h.taskCard(id),
          matching: find.text('${lane.label} · ${ArabicNumbers.formatVerseCount(card.task.verseCount)}'),
        ),
        findsOneWidget,
        reason: '${day.label}: subtitle of $id (no "overdue" text when due today)',
      );
      expect(
        find.descendant(of: h.taskCard(id), matching: find.text('تم')),
        done.contains(id) ? findsOneWidget : findsNothing,
        reason: '${day.label}: "تم" on $id',
      );
    }
    final total = ArabicNumbers.toArabicDigits(day.all.length);
    final doneCount = ArabicNumbers.toArabicDigits(done.length);
    expect(find.text('$doneCount/$total'), findsWidgets, reason: '${day.label}: header counter');
    expect(
      find.descendant(of: find.byType(HeroSection), matching: find.text('$doneCount من $total مهام')),
      findsOneWidget,
      reason: '${day.label}: hero ring caption',
    );
  }

  void expectTomorrowPreview(ExpectedDay tomorrow) {
    expect(find.text('مبارك! أكملت جميع مهام اليوم'), findsOneWidget);
    expect(find.text('مهام الغد'), findsOneWidget);
    final lines = <String>[
      for (final id in tomorrow.newSets) '${SessionType.newMemorization.label}: ${surahRange(id)}',
      for (final id in tomorrow.recent) '${SessionType.recentReview.label}: ${surahRange(id)}',
      for (final id in tomorrow.old) '${SessionType.oldReview.label}: ${surahRange(id)}',
    ];
    for (final line in lines.take(4)) {
      expect(find.text(line), findsOneWidget, reason: 'tomorrow preview line "$line"');
    }
    if (lines.length > 4) {
      expect(find.textContaining('أخرى'), findsOneWidget);
    }
  }

  testWidgets('eight days on the phone: plan, recording, colours, streak, graduation', (tester) async {
    // A tall viewport keeps every home section built (finders only see
    // built widgets); the 360 px width and 1.25× text are the phone's.
    final h = AppHarness(tester, start: Walkthrough.start)..device(size: AppHarness.tallPhone, textScale: 1.25);
    final w = Walkthrough(h);

    // ---------------------------------------------------------- install
    await w.install(name: 'ياسين');
    expect(find.byType(MainScreen), findsOneWidget);
    expect(find.text('مرحبًا ياسين'), findsOneWidget);
    expect(find.text('الأحد، ١٣ سبتمبر'), findsOneWidget, reason: 'today\'s date in the hero');
    expect(h.store.user.name, 'ياسين');

    for (var day = 1; day <= Walkthrough.days.length; day++) {
      final today = Walkthrough.expected(day);
      await w.morning(day);

      // ---------------------------------------------------- morning
      expect(h.store.now.day, today.date.day);
      expect(find.byType(MainScreen), findsOneWidget, reason: '${today.label}: home after relaunch/resume');
      expectPlanOnScreen(tester, h, today, done: {});
      expect(find.text('مبارك! أكملت جميع مهام اليوم'), findsNothing, reason: '${today.label}: not complete yet');
      expect(find.text('٠٪'), findsWidgets, reason: '${today.label}: ring starts at 0 %');
      // The streak survives the night: yesterday's run is shown until today is over.
      final streakBefore = day - 1;
      expect(
        find.descendant(of: find.byType(HeroSection), matching: find.text(ArabicNumbers.formatDayCount(streakBefore))),
        findsOneWidget,
        reason: '${today.label}: streak pill in the morning',
      );
      if (day == 8) {
        // Al-Fatiha left the window on day 4 and comes back purple, on time.
        final old = h.taskCards().where((c) => c.task.lane == SessionType.oldReview).single;
        expect(old.task.set.id, '1:1-7');
        expect(old.task.dueDate, Walkthrough.dateOf(8));
        expect(old.task.overdueDays(h.store.now), 0);
        expect(find.textContaining('متأخر'), findsNothing);
      }

      // -------------------------------------------------- recording
      final done = <String>{};
      for (final id in today.all) {
        h.later();
        final step = await h.recordTask(id);
        done.add(id);
        h.check('${today.label} after $id');
        expect(step.session.setIds, [id]);
        expect(step.session.quality, 0.8, reason: 'modal default quality');
        expect(step.session.type, laneOf(today, id), reason: 'modal pre-fills the lane of the card');
        if (done.length < today.all.length) expectPlanOnScreen(tester, h, today, done: done);

        final isFatihaGraduation = day == 8 && id == '1:1-7';
        expect(
          step.snackBarMessage,
          isFatihaGraduation ? 'ما شاء الله! أتممت حفظ المجموعة' : 'تم تسجيل الجلسة بنجاح',
          reason: '${today.label}: snackbar after $id',
        );
        expect(step.newlyMemorized, isFatihaGraduation ? ['1:1-7'] : isEmpty, reason: '${today.label}: $id');

        // Achievements unlock on the day they are earned, once.
        final expectedUnlocks = <String>[
          if (day == 1) 'first_session',
          if (day == 7 && id == today.all.first) 'streak_7',
          if (isFatihaGraduation) 'fatiha',
        ];
        expect(step.newlyUnlocked, expectedUnlocks, reason: '${today.label}: unlocks after $id');

        if (day == 4 && id == today.newSets.single) {
          // Recording the new set first must not drop or recolour the two
          // planned recent reviews (the bug found on the phone).
          expect(h.taskCards().map((c) => c.task.set.id), today.all);
          expect(h.taskCards().where((c) => c.task.lane == SessionType.recentReview).length, 2);
          expect(h.taskCards().where((c) => c.task.lane == SessionType.oldReview), isEmpty);
        }
      }

      // ------------------------------------------------- evening
      expect(h.store.todayPlan.isComplete, isTrue, reason: today.label);
      expect(find.byType(TaskCard), findsNothing, reason: '${today.label}: cards replaced by the congratulation');
      expect(find.text('١٠٠٪'), findsWidgets);
      expect(
        find.descendant(of: find.byType(HeroSection), matching: find.text(ArabicNumbers.formatDayCount(day))),
        findsOneWidget,
        reason: '${today.label}: streak pill after recording',
      );
      final snapshot = h.store.user.progressOn(h.store.now)!;
      expect(snapshot.tasksDone, today.all.length);
      expect(snapshot.tasksTotal, today.all.length);
      expect(snapshot.progress, 1.0);

      if (day < Walkthrough.days.length) {
        expectTomorrowPreview(Walkthrough.expected(day + 1));
      } else {
        // Day 9 preview: 2:1-10 returns as the first Baqarah old review.
        expectTomorrowPreview(ExpectedDay(9, Walkthrough.dateOf(9),
            newSets: ['2:71-80'], recent: ['2:51-60', '2:61-70'], old: ['2:1-10']));
      }
      h.check('${today.label} evening');
    }

    // ------------------------------------------------- after day 8
    final fatiha = h.store.setById('1:1-7');
    expect(fatiha.status, MemorizationStatus.memorized);
    expect(fatiha.memorizedAt, isNotNull);
    expect(fatiha.reviewCount, 3);
    expect(fatiha.successStreak, 3);
    expect(fatiha.nextReviewAt, DateTime(2026, 9, 25), reason: 'first old interval = the 5-day cycle');
    expect(h.store.setById('2:1-10').successStreak, 2);
    expect(h.store.setById('2:1-10').nextReviewAt, isNull, reason: 'never reviewed as old yet');

    final s = h.store.statistics;
    expect(s.memorizedVerses, 7);
    expect(s.inProgressVerses, 70);
    expect(s.memorizedSurahs, 1);
    expect(s.totalSessions, 22);
    expect(s.totalReviews, 14);
    expect(s.currentStreak, 8);
    expect(s.longestStreak, 8);
    expect(s.daysActive, 8);
    expect(s.averageQuality, closeTo(0.8, 1e-9));
    expect(h.store.user.dailyProgress.length, 8);

    // Home stat cards and achievements strip.
    expect(find.text('+٧٠ قيد الحفظ'), findsOneWidget);
    await h.scrollToEnd();
    expect(find.text('البداية'), findsOneWidget);
    expect(find.text('٧ أيام متتالية'), findsOneWidget);
    expect(find.text('الفاتحة'), findsWidgets);
    expect(h.store.achievements.where((a) => a.isUnlocked).map((a) => a.id), ['first_session', 'fatiha', 'streak_7']);

    // Surahs tab: Al-Fatiha memorized, Al-Baqarah in progress.
    await h.openTab('السور');
    expect(find.text('١٠٠٪'), findsOneWidget, reason: 'Al-Fatiha ring');
    await tester.tap(find.text('الفاتحة').first);
    await h.settle();
    final fatihaCard = tester.widget<VerseSetCard>(find.byType(VerseSetCard).first);
    expect(fatihaCard.verseSet.isMemorized, isTrue);
    expect(find.text('محفوظ'), findsOneWidget);
    expect(find.textContaining('٣ مراجعات · آخر جلسة: اليوم'), findsOneWidget);
    await tester.tap(find.text('البقرة').first);
    await h.settle();
    expect(find.textContaining('التثبيت: ٢/٣'), findsWidgets, reason: 'sets reviewed twice');
    expect(find.textContaining('التثبيت: ٠/٣'), findsOneWidget, reason: 'today\'s new set 2:61-70');
    h.check('surahs after day 8');

    // Stats tab.
    await h.openTab('الإحصائيات');
    expect(find.text('٧ / ٦٢٣٦'), findsOneWidget);
    expect(find.text('٧٠'), findsOneWidget, reason: 'ayat in progress');
    expect(find.text('٢٢'), findsOneWidget, reason: 'total sessions');
    expect(find.text('١٤'), findsOneWidget, reason: 'review sessions');
    expect(find.text('٨ أيام'), findsNWidgets(3), reason: 'current, longest, active');
    expect(find.text('٨٠٪'), findsOneWidget, reason: 'average quality');
    expect(find.text('اليوم'), findsOneWidget, reason: 'last activity');
    h.check('stats after day 8');

    // Schedule tab: today is complete, tomorrow starts with the new set.
    await h.openTab('الجدول');
    final week = h.store.weekPlan;
    expect(week.length, 7);
    expect(week.first.isComplete, isTrue);
    expect(week[1].newTasks.single.set.id, '2:71-80');
    expect(week[1].oldTasks.single.set.id, '2:1-10');
    final today8 = tester.widget<DaySchedule>(find.byType(DaySchedule).first);
    expect(today8.isToday, isTrue);
    expect(today8.plan.date, Walkthrough.dateOf(8));
    expect(find.text('اليوم'), findsOneWidget);
    expect(find.text('غدًا'), findsOneWidget);
    expect(find.text('٤/٤'), findsOneWidget, reason: 'today: 4 of 4 done');
    expect(find.text('٤ مهام'), findsWidgets, reason: 'tomorrow: 4 tasks');
    await h.scrollToEnd();
    expect(find.text('آيات جديدة يوميًا'), findsOneWidget, reason: 'settings reachable below the week');
    h.expectClean('schedule after day 8');
  });

  testWidgets('a day change while the app stays open re-plans on resume, not before', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    final w = Walkthrough(h);
    await w.install(name: '');
    await w.completeDay(1);
    expect(find.text('مبارك! أكملت جميع مهام اليوم'), findsOneWidget);

    // Midnight passes with the app in the foreground: nothing changes until
    // the OS resumes the app (or it is relaunched).
    h.nextDay();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('مبارك! أكملت جميع مهام اليوم'), findsOneWidget);
    expect(h.store.todayPlan.date, Walkthrough.dateOf(1));

    await h.resume();
    expect(h.store.todayPlan.date, Walkthrough.dateOf(2));
    await h.scrollToTop();
    expect(find.text('الإثنين، ١٤ سبتمبر'), findsOneWidget);
    await h.scrollTo(find.byType(TodayFocus));
    expect(h.taskCards().map((c) => c.task.set.id), ['2:1-10', '1:1-7']);
    h.expectClean('after resume');
  });

  testWidgets('a relaunch keeps everything: name, progress, plan, theme, settings', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    final w = Walkthrough(h);
    await w.install(name: 'ياسين');
    await w.completeDay(1);
    await h.scrollTo(find.byType(TodayFocus));
    expect(find.text('مبارك! أكملت جميع مهام اليوم'), findsOneWidget);
    await h.store.updateSettings((s) => s.copyWith(dailyVerseTarget: 20, themeMode: ThemeMode.dark));

    await h.relaunch();
    expect(Theme.of(tester.element(find.byType(MainScreen))).brightness, Brightness.dark);
    expect(find.text('مرحبًا ياسين'), findsOneWidget);
    expect(h.store.settings.dailyVerseTarget, 20);
    expect(h.store.sessions.length, 1);
    // Raising the target to 20 ayat applies to today as well: Al-Fatiha (7,
    // done) plus Al-Baqarah 1-10 now fit, so the day is open again.
    await h.scrollTo(find.byType(TodayFocus));
    expect(find.text('مبارك! أكملت جميع مهام اليوم'), findsNothing);
    expect(h.taskCards().map((c) => (c.task.set.id, c.task.done)), [('1:1-7', true), ('2:1-10', false)]);
    expect(find.text('١/٢'), findsWidgets);
    h.expectClean('after relaunch');
  });
}
