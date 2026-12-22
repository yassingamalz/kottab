import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/widgets/shared/custom_switch.dart';

import '../support/app_harness.dart';
import '../support/walkthrough.dart';

void main() {
  Future<void> pump(WidgetTester tester, {required bool value, ValueChanged<bool>? onChanged}) =>
      tester.pumpWidget(MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Center(child: CustomSwitch(value: value, onChanged: onChanged, label: 'تذكير يومي')),
          ),
        ),
      ));

  testWidgets('is announced as a labelled switch with its state', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, value: true, onChanged: (_) {});
    expect(
      tester.getSemantics(find.byType(CustomSwitch)),
      matchesSemantics(
        label: 'تذكير يومي',
        hasToggledState: true,
        isToggled: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    await pump(tester, value: false);
    expect(
      tester.getSemantics(find.byType(CustomSwitch)),
      containsSemantics(label: 'تذكير يومي', isToggled: false, isEnabled: false, hasTapAction: false),
    );
    semantics.dispose();
  });

  testWidgets('takes taps on a 48 px high target; the drawn switch keeps its size', (tester) async {
    final taps = <bool>[];
    await pump(tester, value: false, onChanged: taps.add);
    expect(tester.getSize(find.byType(CustomSwitch)), const Size(48, 48));
    expect(tester.getSize(find.byType(AnimatedContainer)), const Size(48, 28));
    await tester.tapAt(tester.getCenter(find.byType(CustomSwitch)) + const Offset(0, 21));
    expect(taps, [true]);
  });

  testWidgets('every switch in the settings has a label and meets the Android tap target', (tester) async {
    final semantics = tester.ensureSemantics();
    final h = AppHarness(tester, start: Walkthrough.start)..device();
    await Walkthrough(h).fastForward(2);
    for (final screen in {'الإشعارات': 3, 'المظهر': 1}.entries) {
      await h.openDrawerItem('الإعدادات');
      await tester.tap(find.text(screen.key));
      await h.settle();
      final switches = tester.widgetList<CustomSwitch>(find.byType(CustomSwitch)).toList();
      expect(switches, hasLength(screen.value), reason: screen.key);
      expect({for (final s in switches) s.label}, hasLength(screen.value), reason: 'one label each');
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await h.relaunch();
    }
    semantics.dispose();
  });
}
