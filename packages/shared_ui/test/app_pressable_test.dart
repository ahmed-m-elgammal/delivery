import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// Press feedback (tasks 5.21): a tap shrinks and ticks, a scroll does
/// neither.
void main() {
  final haptics = <String>[];

  setUp(() {
    haptics.clear();
    AppHaptics.turnOnForTests();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add('${call.arguments}');
          }
          return null;
        });
  });

  tearDown(() {
    AppHaptics.turnOnForTests();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Widget scene(Widget child) =>
      MaterialApp(home: Scaffold(body: Center(child: child)));

  double scaleOf(WidgetTester tester) =>
      tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

  testWidgets('a press shrinks the child and ticks on release', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      scene(
        AppPressable(
          haptic: AppHaptic.selection,
          child: TextButton(
            onPressed: () => taps++,
            child: const Text('add'),
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('add')),
    );
    await tester.pumpAndSettle();
    expect(scaleOf(tester), AppMotion.pressScale);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(haptics, ['HapticFeedbackType.selectionClick']);
    expect(scaleOf(tester), 1);
  });

  testWidgets('a finger that travels is a scroll: no shrink, no haptic', (
    tester,
  ) async {
    await tester.pumpWidget(
      scene(
        AppPressable(
          haptic: AppHaptic.selection,
          child: TextButton(onPressed: () {}, child: const Text('add')),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('add')),
    );
    await gesture.moveBy(const Offset(0, AppMotion.pressSlop * 2));
    await tester.pumpAndSettle();
    expect(scaleOf(tester), 1);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(haptics, isEmpty);
  });

  testWidgets('a disabled pressable stays still and quiet', (tester) async {
    await tester.pumpWidget(
      scene(
        const AppPressable(
          enabled: false,
          haptic: AppHaptic.selection,
          child: Text('add'),
        ),
      ),
    );

    await tester.tap(find.text('add'));
    await tester.pumpAndSettle();
    expect(scaleOf(tester), 1);
    expect(haptics, isEmpty);
  });

  testWidgets('haptics off for tests play nothing', (tester) async {
    AppHaptics.turnOffForTests();
    await tester.pumpWidget(
      scene(
        AppPressable(
          haptic: AppHaptic.selection,
          child: TextButton(onPressed: () {}, child: const Text('add')),
        ),
      ),
    );

    await tester.tap(find.text('add'));
    await tester.pumpAndSettle();
    expect(haptics, isEmpty);
  });

  testWidgets('a button plays the haptic it is given', (tester) async {
    var pressed = 0;
    await tester.pumpWidget(
      scene(
        AppButton(
          label: 'Place order',
          haptic: AppHaptic.success,
          onPressed: () => pressed++,
        ),
      ),
    );

    await tester.tap(find.text('Place order'));
    await tester.pumpAndSettle();
    expect(pressed, 1);
    expect(haptics, ['HapticFeedbackType.lightImpact']);
  });
}
