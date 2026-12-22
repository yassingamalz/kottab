import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/app_repository.dart';
import 'package:kottab/main.dart';
import 'package:kottab/models/memorization_session.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/services/backup_service.dart';
import 'package:kottab/services/notification_service.dart';
import 'package:kottab/widgets/home/today_focus.dart';
import 'package:kottab/widgets/sessions/add_session_modal.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Drives the real app (`KottabApp` on a `SharedPreferences` mock) the way
/// the owner drives it on the phone: launch, tap a task, save the modal,
/// move the clock to the next day, come back to the app, relaunch it.
///
/// Every step pumps the real widget tree — providers, store, repository and
/// screens included — so what a test asserts is what the phone shows.
class AppHarness {
  AppHarness(this.tester, {required DateTime start}) : now = start;

  static const Size phone = Size(360, 640);

  /// Tall enough for the whole home screen (worst case: eight tasks at
  /// 1.3× text) to lay out without scrolling, for full-page goldens.
  static const Size tallPhone = Size(360, 2100);

  final WidgetTester tester;

  /// The injected clock. Advance it, then [resume] or [relaunch].
  DateTime now;

  AppStore? _store;
  int _launches = 0;

  AppStore get store => _store!;

  /// Stands in for the notification plugin; null runs the real service,
  /// which finds no plugin under `flutter test` and reports "unavailable".
  NotificationService? notifications;

  /// Stand in for the share sheet and file picker, and for the storage.
  BackupService? backup;
  AppRepository? repository;

  final List<String> _exceptions = [];

  /// Framework errors (overflows, unhandled exceptions) collected so far,
  /// labelled with the step they were caught at.
  List<String> get exceptions => List.unmodifiable(_exceptions);

  // ------------------------------------------------------------- device

  /// Emulates the phone: logical size, pixel ratio 1 and the system font
  /// scale (Android "Large" is ~1.25×; the app clamps at 1.3×).
  void device({Size size = phone, double textScale = 1.0}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  // ------------------------------------------------------------- launch

  /// Fresh install: empty storage.
  static void freshInstall() => SharedPreferences.setMockInitialValues({});

  /// Starts the app on whatever is in storage (a "cold start"). Returns the
  /// store so tests can also read state directly. [onboarding] null: as
  /// stored, like `main()`.
  Future<AppStore> launch({bool? onboarding = false, ThemeMode? theme}) async {
    // Tear the previous tree down first: `pumpWidget` would otherwise
    // update the existing `KottabApp` element in place (same type, same
    // position) and keep its providers, screens and scroll offsets alive.
    if (_store != null) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
    final s = AppStore(repository: repository ?? AppRepository(), clock: () => now);
    await s.load();
    if (theme != null) await s.updateSettings((c) => c.copyWith(themeMode: theme));
    _store = s;
    _launches += 1;
    await tester.pumpWidget(KottabApp(key: ValueKey('launch $_launches'), store: s, showOnboarding: onboarding, notifications: notifications, backup: backup));
    await settle();
    return s;
  }

  /// Kills and reopens the app: a new store is loaded from the same
  /// storage, so persistence is exercised on every relaunch.
  Future<AppStore> relaunch() => launch();

  /// The phone was in the background (long enough for the date to change)
  /// and the app is brought back to the front. This is the path that
  /// re-plans the day: `KottabApp` calls `refreshIfDayChanged()` on resume.
  Future<void> resume() async {
    await _lifecycle(AppLifecycleState.paused);
    await _lifecycle(AppLifecycleState.resumed);
    await settle();
  }

  Future<void> _lifecycle(AppLifecycleState state) {
    return tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.lifecycle.name,
      const StringCodec().encodeMessage(state.toString()),
      (_) {},
    );
  }

  /// Moves the clock to [hour] o'clock on the next calendar day.
  void nextDay({int hour = 9}) {
    now = DateTime(now.year, now.month, now.day + 1, hour);
  }

  /// Moves the clock forward inside the same day (sessions get distinct ids
  /// and a realistic order).
  void later({int minutes = 5}) => now = now.add(Duration(minutes: minutes));

  // --------------------------------------------------------------- pump

  /// Lets transitions, ripples and the hero ring animation (900 ms) finish,
  /// so the screen is in a steady state. (A visible snackbar does not keep
  /// frames scheduled; see [dismissSnackBar].)
  Future<void> settle() async {
    await tester.pump();
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
  }

  /// Advances time without waiting for animations to end — for screens that
  /// keep an indeterminate spinner running (e.g. behind a confirm dialog).
  Future<void> pumpFor(Duration duration) async {
    await tester.pump();
    await tester.pump(duration);
  }

  /// Waits out a floating snackbar (3 s) so it is not in the next capture.
  Future<void> dismissSnackBar() async {
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
  }

  /// Records any framework error reported since the last call under
  /// [where]; call after every step you want checked.
  void check(String where) {
    final e = tester.takeException();
    if (e != null) _exceptions.add('$where: $e');
  }

  /// Fails with every collected error (and the current one).
  void expectClean(String where) {
    check(where);
    expect(_exceptions, isEmpty, reason: _exceptions.join('\n'));
  }

  // ------------------------------------------------------------ navigate

  /// Taps a bottom-navigation destination by its Arabic label
  /// (الرئيسية، السور، الإحصائيات، الجدول).
  Future<void> openTab(String label) async {
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));
    await settle();
  }

  Future<void> openDrawer() async {
    await tester.tap(find.descendant(of: find.byType(AppBar), matching: find.byIcon(Icons.menu)));
    await settle();
  }

  /// Taps the drawer item with [title] (opens the drawer first; the item
  /// list scrolls on short screens).
  Future<void> openDrawerItem(String title) async {
    await openDrawer();
    final item = find.descendant(of: find.byType(Drawer), matching: find.text(title));
    await tester.scrollUntilVisible(
      item,
      100,
      scrollable: find.descendant(of: find.byType(Drawer), matching: find.byType(Scrollable)).first,
    );
    await settle();
    await tester.tap(item);
    await settle();
  }

  /// Scrolls the first visible scrollable until [finder] is on screen.
  Future<void> scrollTo(Finder finder, {double delta = 150}) async {
    await tester.scrollUntilVisible(finder, delta, scrollable: find.byType(Scrollable).first);
    await settle();
  }

  /// Jumps the current screen's list back to the top (the hero section is
  /// only built while it is near the viewport).
  Future<void> scrollToTop() async {
    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await settle();
  }

  /// Scrolls every lazily built section of the current screen into
  /// existence (overflows in lazy lists only surface once built).
  Future<void> scrollToEnd({Finder? scrollable, int pages = 12}) async {
    final list = scrollable ?? find.byType(Scrollable).first;
    for (var i = 0; i < pages; i++) {
      await tester.drag(list, const Offset(0, -600), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
    }
    await settle();
  }

  // -------------------------------------------------------------- tasks

  /// The task cards currently on screen, in display order.
  List<TaskCard> taskCards() => tester.widgetList<TaskCard>(find.byType(TaskCard)).toList();

  /// The card for the task whose range is [taskId] (a set id such as
  /// `2:10-17`, or the range of a multi-set task such as `2:1-25`).
  Finder taskCard(String taskId) => find.byWidgetPredicate((w) => w is TaskCard && w.task.id == taskId);

  /// Taps the task card [taskId] on the home screen, keeps the modal's
  /// defaults (suggested lane, 80 % quality) unless overridden, saves, and
  /// reports what the app showed and stored.
  Future<RecordedStep> recordTask(
    String taskId, {
    double? quality,
    SessionType? type,
    bool dismissSnack = true,
  }) async {
    final card = taskCard(taskId);
    await scrollTo(card);
    await tester.tap(card);
    await settle();
    expect(find.byType(AddSessionModal), findsOneWidget, reason: 'modal opens for $taskId');
    if (type != null) {
      await tester.tap(find.descendant(of: find.byType(AddSessionModal), matching: find.text(type.label)));
      await settle();
    }
    if (quality != null) await setQuality(quality);
    final memorizedBefore = {for (final s in store.allSets) if (s.isMemorized) s.id};
    final unlockedBefore = {for (final a in store.achievements) if (a.isUnlocked) a.id};
    final before = store.sessions.length;
    await tester.tap(find.descendant(of: find.byType(AddSessionModal), matching: find.text('حفظ')));
    await settle();
    expect(find.byType(AddSessionModal), findsNothing, reason: 'modal closes after saving $taskId');
    expect(store.sessions.length, before + 1, reason: 'one session recorded for $taskId');
    final snack = find.descendant(of: find.byType(SnackBar), matching: find.byType(Text));
    final message = snack.evaluate().isEmpty ? null : tester.widget<Text>(snack.first).data;
    if (dismissSnack) await dismissSnackBar();
    return RecordedStep(
      session: store.sessions.last,
      snackBarMessage: message,
      newlyMemorized: [for (final s in store.allSets) if (s.isMemorized && !memorizedBefore.contains(s.id)) s.id],
      newlyUnlocked: [for (final a in store.achievements) if (a.isUnlocked && !unlockedBefore.contains(a.id)) a.id],
    );
  }

  /// Sets the quality slider of the open modal (10 % steps) through the
  /// slider's own callback, exactly as a drag would.
  Future<void> setQuality(double quality) async {
    final slider = find.descendant(of: find.byType(AddSessionModal), matching: find.byType(Slider));
    tester.widget<Slider>(slider).onChanged!(quality);
    await settle();
  }

  /// Records every pending task of today's plan through the UI, in the
  /// order the home screen lists them (new → recent → old), five minutes
  /// apart. Returns the task ids recorded.
  Future<List<String>> recordAllPending() async {
    final ids = <String>[];
    for (final task in store.todayPlan.allTasks.where((t) => !t.done)) {
      later();
      await recordTask(task.id);
      ids.add(task.id);
    }
    return ids;
  }
}

/// What one trip through the session modal produced.
class RecordedStep {
  final MemorizationSession session;

  /// Text of the snackbar shown after saving (null when none was shown).
  final String? snackBarMessage;
  final List<String> newlyMemorized;
  final List<String> newlyUnlocked;

  const RecordedStep({
    required this.session,
    required this.snackBarMessage,
    required this.newlyMemorized,
    required this.newlyUnlocked,
  });
}
