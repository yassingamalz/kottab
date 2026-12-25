import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/app_repository.dart';
import 'package:kottab/main.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/screens/achievements_screen.dart';
import 'package:kottab/screens/activity_detail_screen.dart';
import 'package:kottab/screens/main_screen.dart';
import 'package:kottab/screens/onboarding_screen.dart';
import 'package:kottab/screens/weekly_detail_screen.dart';
import 'package:kottab/widgets/home/today_focus.dart';
import 'package:kottab/widgets/schedule/settings_item.dart';
import 'package:kottab/widgets/sessions/add_session_modal.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late DateTime now;

  Future<AppStore> store() async {
    final s = AppStore(repository: AppRepository(), clock: () => now);
    await s.load();
    return s;
  }

  Future<void> pumpApp(WidgetTester tester, AppStore s, {bool onboarding = false}) async {
    await tester.pumpWidget(KottabApp(store: s, showOnboarding: onboarding));
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// Starts pending transitions and advances them to completion.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 700));
  }

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 9, 1, 9);
  });

  testWidgets('first run shows onboarding; finishing it lands on the main screen', (tester) async {
    phone(tester);
    final s = await store();
    await pumpApp(tester, s, onboarding: true);
    expect(find.byType(OnboardingScreen), findsOneWidget);
    // Skip tutorial, skip name.
    await tester.tap(find.text('تخطي').first);
    await settle(tester);
    await tester.tap(find.text('تخطي').first);
    await settle(tester);
    expect(find.byType(MainScreen), findsOneWidget);
    expect(await s.repository.isOnboardingDone(), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('all four tabs render at 360x640 without layout exceptions', (tester) async {
    phone(tester);
    final s = await store();
    await pumpApp(tester, s);
    final errors = <String>[];
    void check(String where) {
      final e = tester.takeException();
      if (e != null) errors.add('$where: $e');
    }
    check('home');
    for (final label in ['السور', 'الإحصائيات', 'الجدول']) {
      await tester.tap(find.text(label));
      await tester.pump(const Duration(milliseconds: 800));
      check(label);
    }
    expect(errors, isEmpty, reason: errors.join('\n'));
  });

  testWidgets('every tab renders at a large system font size (1.3×) without overflow', (tester) async {
    // Android "Large" text is ~1.25×; the achievements strip used to overflow there.
    phone(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final s = await store();
    // Some progress so that rings, chips and the activity list are populated.
    await s.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: 0.8);
    await pumpApp(tester, s);
    final errors = <String>[];
    void check(String where) {
      final e = tester.takeException();
      if (e != null) errors.add('$where: $e');
    }
    // Lists lay out lazily: scroll whatever page is on screen to its end so
    // every section gets built (drag by coordinates: the top route wins).
    Future<void> scrollToEnd(String where) async {
      for (var i = 0; i < 12; i++) {
        await tester.dragFrom(const Offset(180, 400), const Offset(0, -600));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 400));
      check(where);
    }
    check('home');
    // The three "see all" detail screens reached from the home tab.
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
    for (final screen in const <Widget>[WeeklyDetailScreen(), ActivityDetailScreen(), AchievementsScreen()]) {
      navigator.push(MaterialPageRoute<void>(builder: (_) => screen));
      await tester.pump(const Duration(milliseconds: 800));
      check('$screen');
      await scrollToEnd('$screen (scrolled)');
      navigator.pop();
      await tester.pump(const Duration(milliseconds: 800));
    }
    await scrollToEnd('home (scrolled)');
    for (final label in ['السور', 'الإحصائيات', 'الجدول']) {
      await tester.tap(find.text(label));
      await tester.pump(const Duration(milliseconds: 800));
      check(label);
      await scrollToEnd('$label (scrolled)');
    }
    expect(errors, isEmpty, reason: errors.join('\n'));
  });

  testWidgets('dark theme renders every tab without exceptions', (tester) async {
    phone(tester);
    final s = await store();
    await s.updateSettings((c) => c.copyWith(themeMode: ThemeMode.dark));
    await pumpApp(tester, s);
    expect(Theme.of(tester.element(find.byType(MainScreen))).brightness, Brightness.dark);
    for (final label in ['السور', 'الإحصائيات', 'الجدول']) {
      await tester.tap(find.text(label));
      await tester.pump(const Duration(milliseconds: 800));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('tap today\'s task → modal → save records the session and completes the plan', (tester) async {
    phone(tester);
    final s = await store();
    await pumpApp(tester, s);
    expect(s.todayPlan.newTasks.single.id, '1:1-7');

    // Scroll to today's task card ("الفاتحة ١-٧") and tap it.
    final card = find.byType(TaskCard);
    await tester.scrollUntilVisible(card, 150, scrollable: find.byType(Scrollable).first);
    await settle(tester);
    expect(find.textContaining('الفاتحة ١-٧'), findsWidgets);
    await tester.tap(card.first);
    await settle(tester);
    expect(find.byType(AddSessionModal), findsOneWidget);
    expect(find.text('حفظ جديد'), findsWidgets);

    await tester.tap(find.text('حفظ').last);
    await settle(tester);

    expect(find.byType(AddSessionModal), findsNothing);
    expect(s.sessions.length, 1);
    expect(s.sessions.single.setIds, ['1:1-7']);
    expect(s.todayPlan.isComplete, isTrue);
    expect(find.text('مبارك! أكملت جميع مهام اليوم'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('surahs tab: expanding a surah and tapping a set opens the modal with that set', (tester) async {
    phone(tester);
    final s = await store();
    await pumpApp(tester, s);
    await tester.tap(find.text('السور'));
    await settle(tester);
    await tester.tap(find.text('البقرة').first);
    await settle(tester);
    final set = find.textContaining('الآيات ١٠-١٧');
    await tester.scrollUntilVisible(set, 150, scrollable: find.byType(Scrollable).last);
    await settle(tester);
    await tester.tap(set.first);
    await settle(tester);
    expect(find.byType(AddSessionModal), findsOneWidget);
    await tester.tap(find.text('حفظ').last);
    await settle(tester);
    expect(s.sessions.single.setIds, ['2:10-17']);
    expect(s.sessions.single.type, SessionType.newMemorization);
    expect(tester.takeException(), isNull);
  });

  testWidgets('schedule tab shows 7 days and the algorithm settings change the plan', (tester) async {
    phone(tester);
    final s = await store();
    await pumpApp(tester, s);
    await tester.tap(find.text('الجدول'));
    await settle(tester);
    expect(find.text('اليوم'), findsWidgets);
    expect(s.weekPlan.length, 7);
    // Increase the daily verse target via the first stepper.
    await tester.tap(find.text('خطة الحفظ'));
    await settle(tester);
    await tester.scrollUntilVisible(find.text('آيات جديدة في اليوم'), 200, scrollable: find.byType(Scrollable).last);
    await settle(tester);
    final plus = find.descendant(of: find.byType(SettingsItem).first, matching: find.byIcon(Icons.add));
    await tester.tap(plus);
    await settle(tester);
    expect(s.settings.dailyVerseTarget, 11);
    expect(s.todayPlan.newTasks.length, 1); // 7 is closer to 11 than 16: still one set
    expect(tester.takeException(), isNull);
  });
}
