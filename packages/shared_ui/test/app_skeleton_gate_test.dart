import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'test_wrap.dart';

Widget _gate(ValueNotifier<bool> loading) {
  return ValueListenableBuilder<bool>(
    valueListenable: loading,
    builder: (context, value, _) => AppSkeletonGate(
      loading: value,
      skeleton: const Text('skeleton'),
      builder: (context) => const Text('content'),
    ),
  );
}

void main() {
  testWidgets('a load that finishes inside the delay never shows a skeleton', (
    tester,
  ) async {
    final loading = ValueNotifier<bool>(true);
    addTearDown(loading.dispose);
    await tester.pumpWidget(wrapForTest(_gate(loading)));

    // 80ms in, still inside the 150ms delay: nothing on screen, not a flash
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('skeleton'), findsNothing);

    loading.value = false;
    await tester.pump();
    expect(find.text('content'), findsOneWidget);
    expect(find.text('skeleton'), findsNothing);

    // and no timer left behind brings it back
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('skeleton'), findsNothing);
  });

  testWidgets(
    'a slow load shows the skeleton and keeps it long enough to settle',
    (tester) async {
      final loading = ValueNotifier<bool>(true);
      addTearDown(loading.dispose);
      await tester.pumpWidget(wrapForTest(_gate(loading)));

      await tester.pump(const Duration(milliseconds: 149));
      expect(find.text('skeleton'), findsNothing);

      await tester.pump(const Duration(milliseconds: 2));
      expect(find.text('skeleton'), findsOneWidget);

      // the data lands 50ms after the skeleton appeared: it still owes its minimum
      await tester.pump(const Duration(milliseconds: 50));
      loading.value = false;
      await tester.pump();
      expect(find.text('skeleton'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('skeleton'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('skeleton'), findsNothing);
      expect(find.text('content'), findsOneWidget);
    },
  );

  testWidgets('with motion off it is a pass-through: no wait, no timers', (
    tester,
  ) async {
    AppMotion.turnOffForTests();
    addTearDown(AppMotion.turnOnForTests);
    final loading = ValueNotifier<bool>(true);
    addTearDown(loading.dispose);
    await tester.pumpWidget(wrapForTest(_gate(loading)));

    // the skeleton is simply the loading state, on the first frame
    expect(find.text('skeleton'), findsOneWidget);

    loading.value = false;
    await tester.pump();
    expect(find.text('content'), findsOneWidget);
    expect(find.text('skeleton'), findsNothing);
  });

  testWidgets('a refresh while the skeleton is up does not blink it away', (
    tester,
  ) async {
    final loading = ValueNotifier<bool>(true);
    addTearDown(loading.dispose);
    await tester.pumpWidget(wrapForTest(_gate(loading)));

    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('skeleton'), findsOneWidget);

    // the first load lands, then the next one starts before the minimum is up
    loading.value = false;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    loading.value = true;
    await tester.pump();
    expect(find.text('skeleton'), findsOneWidget);

    // the second load takes a while: the skeleton stays, never blinking
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('skeleton'), findsOneWidget);
    expect(find.text('content'), findsNothing);

    loading.value = false;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('content'), findsOneWidget);
  });
}
