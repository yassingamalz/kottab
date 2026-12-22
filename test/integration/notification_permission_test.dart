import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/screens/main_screen.dart';
import 'package:kottab/widgets/shared/custom_switch.dart';

import '../support/app_harness.dart';
import '../support/fake_notifications.dart';
import '../support/walkthrough.dart';

/// Android 13+ keeps every notification back until the user agrees, so the
/// reminder that is on by default has to ask for it.
void main() {
  Future<(AppHarness, FakeNotifications)> onboard(WidgetTester tester, {required bool allow}) async {
    final notifications = FakeNotifications()
      ..permissionGranted = false
      ..answer = allow;
    final h = AppHarness(tester, start: Walkthrough.start)
      ..device()
      ..notifications = notifications;
    AppHarness.freshInstall();
    await h.launch(onboarding: true);
    for (final button in ['تخطي', 'متابعة', 'متابعة']) {
      await tester.tap(find.text(button).first);
      await h.settle();
      expect(notifications.calls, isNot(contains('permission')), reason: 'not before the end');
    }
    await tester.tap(find.text('لا، أبدأ من الفاتحة'));
    await h.settle();
    expect(find.byType(MainScreen), findsOneWidget);
    return (h, notifications);
  }

  Future<List<bool>> switches(WidgetTester tester, AppHarness h) async {
    await h.openDrawerItem('الإشعارات');
    return tester.widgetList<CustomSwitch>(find.byType(CustomSwitch)).map((s) => s.value).toList();
  }

  testWidgets('the end of onboarding asks once; allowed', (tester) async {
    final (h, notifications) = await onboard(tester, allow: true);
    expect(notifications.calls.where((c) => c == 'permission'), hasLength(1));
    expect(await switches(tester, h), [true, true, true]);
    expect(find.textContaining('النظام لا يسمح'), findsNothing);

    await h.relaunch();
    expect(notifications.calls.where((c) => c == 'permission'), hasLength(1), reason: 'never again by itself');
  });

  testWidgets('denied: settings say so, and follow the system when it changes', (tester) async {
    final (h, notifications) = await onboard(tester, allow: false);
    expect((await switches(tester, h)).first, isFalse);
    expect(find.textContaining('النظام لا يسمح'), findsOneWidget);

    // Still refused from the switch: the hint about the system settings.
    await tester.tap(find.byType(CustomSwitch).first);
    await h.settle();
    expect(find.textContaining('فعّلها من إعدادات النظام'), findsOneWidget);
    await h.dismissSnackBar();

    // Allowed in the system settings, then back to the app.
    notifications.permissionGranted = true;
    await h.resume();
    expect(find.textContaining('النظام لا يسمح'), findsNothing);
    expect(tester.widget<CustomSwitch>(find.byType(CustomSwitch).first).value, isTrue);
  });
}
