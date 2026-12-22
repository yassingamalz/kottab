import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/app_repository.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/screens/load_error_screen.dart';
import 'package:kottab/screens/main_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/app_harness.dart';
import '../support/fake_backup.dart';
import '../support/walkthrough.dart';

/// Stored data that cannot be read must stop the app from carrying on with
/// empty progress and saving that over the real one.
void main() {
  /// Four days of progress, then the document [key] is damaged by [damage].
  Future<(AppHarness, String)> damaged(WidgetTester tester, String key, String Function(String) damage) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).fastForward(4);
    await h.store.updateSettings((s) => s); // written on the first change only
    final prefs = await SharedPreferences.getInstance();
    final broken = damage(prefs.getString(key)!);
    await prefs.setString(key, broken);
    return (h, broken);
  }

  String truncate(String raw) => raw.substring(0, raw.length ~/ 2);

  for (final key in [
    AppRepository.keyUser,
    AppRepository.keySettings,
    AppRepository.keySets,
    AppRepository.keySessions,
  ]) {
    testWidgets('a truncated $key shows the error screen, keeps a copy and writes nothing', (tester) async {
      final (h, broken) = await damaged(tester, key, truncate);
      await h.relaunch();
      expect(find.byType(LoadErrorScreen), findsOneWidget);
      expect(find.byType(MainScreen), findsNothing);
      h.nextDay();
      await h.resume();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(key), broken, reason: 'the original is untouched');
      expect((await AppRepository().unreadableCopies())[key], [broken]);
      h.expectClean('error screen');
    });
  }

  testWidgets('one unreadable set or session is not dropped silently either', (tester) async {
    final (h, _) = await damaged(
        tester, AppRepository.keySets, (raw) => raw.replaceFirst('"surahId":1', '"surahId":"?"'));
    await h.relaunch();
    expect(find.byType(LoadErrorScreen), findsOneWidget);
  });

  testWidgets('the error screen fits a small screen with large text', (tester) async {
    final (h, _) = await damaged(tester, AppRepository.keySets, truncate);
    h.device(textScale: 1.3);
    await h.relaunch();
    h.expectClean('error screen at 1.3');
  });

  testWidgets('continue: opens with what was readable; the copy outlives the next saves', (tester) async {
    final (h, broken) = await damaged(tester, AppRepository.keySets, truncate);
    await h.relaunch();
    await tester.ensureVisible(find.text('المتابعة بما أمكن قراءته'));
    await tester.tap(find.text('المتابعة بما أمكن قراءته'));
    await h.settle();
    expect(find.textContaining('لن يظهر'), findsOneWidget, reason: 'says what is lost, and asks');
    await tester.tap(find.text('متابعة'));
    await h.settle();
    expect(find.byType(MainScreen), findsOneWidget);
    expect(h.store.sessions, isNotEmpty, reason: 'the history was readable');
    await h.recordAllPending();

    await h.relaunch();
    expect(find.byType(MainScreen), findsOneWidget, reason: 'the error does not come back');
    expect((await AppRepository().unreadableCopies())[AppRepository.keySets], [broken]);
  });

  testWidgets('import from the error screen brings the backup back', (tester) async {
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).fastForward(4);
    FakeBackup.shared.clear();
    final backup = h.store.exportJson();
    final sessions = h.store.sessions.length;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppRepository.keySets, '{"1:1-7":{');
    h.backup = FakeBackup(backup);
    await AppRepository().setOnboardingDone(true);
    await h.launch(onboarding: null);
    await tester.tap(find.text('استيراد نسخة احتياطية'));
    await h.settle();
    expect(find.byType(MainScreen), findsOneWidget);
    expect(h.store.sessions.length, sessions);
    expect(h.store.setById('1:1-7').isStarted, isTrue);

    // The damaged document can still be shared from the data settings.
    await h.openDrawerItem('النسخ الاحتياطي');
    await h.scrollTo(find.text('مشاركة البيانات التالفة'));
    await tester.tap(find.text('مشاركة البيانات التالفة'));
    await h.settle();
    expect(FakeBackup.shared, isNotEmpty);
  });

  testWidgets('the copy can be shared', (tester) async {
    final (h, broken) = await damaged(tester, AppRepository.keySets, truncate);
    FakeBackup.shared.clear();
    h.backup = const FakeBackup(null);
    await h.relaunch();
    await tester.tap(find.text('مشاركة نسخة من البيانات التالفة'));
    await h.settle();
    expect((FakeBackup.shared.single['documents'] as Map)[AppRepository.keySets], [broken]);
  });

  testWidgets('storage that cannot be opened at all: only a retry', (tester) async {
    AppHarness.freshInstall();
    final repository = _ClosedOnce();
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    h.repository = repository;
    await h.launch();
    expect(find.byType(LoadErrorScreen), findsOneWidget);
    expect(find.text('المتابعة بما أمكن قراءته'), findsNothing);
    await tester.tap(find.text('إعادة المحاولة'));
    await h.settle();
    expect(find.byType(MainScreen), findsOneWidget);
  });

  test('damaged twice: both copies stay; a reset removes them', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({AppRepository.keySets: '{one'});
    final store = AppStore(clock: () => Walkthrough.start);
    await store.load();
    await store.load();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppRepository.keySets, '{two');
    await store.load();
    expect((await store.repository.unreadableCopies())[AppRepository.keySets], ['{one', '{two']);
    await store.resetAll();
    expect(await store.repository.unreadableCopies(), isEmpty);
  });
}

class _ClosedOnce extends AppRepository {
  bool _closed = true;

  @override
  Future<AppSnapshot> load({required DateTime now, bool acceptUnreadable = false}) {
    if (_closed) {
      _closed = false;
      throw StateError('storage');
    }
    return super.load(now: now, acceptUnreadable: acceptUnreadable);
  }
}
