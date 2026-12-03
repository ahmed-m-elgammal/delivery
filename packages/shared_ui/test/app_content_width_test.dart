import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// AppContentWidth boundary behavior (Ali 52780749): below the
/// tablet breakpoint the child fills the screen untouched; at it the
/// centered capped column kicks in; fillHeight: false shrinks to the
/// child in loose-height slots.
void main() {
  const childKey = Key('child');

  Widget probe({bool fillHeight = true}) {
    return MaterialApp(
      home: Scaffold(
        body: AppContentWidth(
          fillHeight: fillHeight,
          child: Container(key: childKey, color: Colors.red),
        ),
      ),
    );
  }

  Future<void> pumpAt(WidgetTester tester, double width, Widget w) async {
    tester.view.physicalSize = Size(width * 3, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(w);
  }

  testWidgets('599 px wide: child fills the full width', (tester) async {
    await pumpAt(tester, AppLayout.tabletBreakpoint - 1, probe());
    expect(tester.getSize(find.byKey(childKey)).width, 599);
  });

  testWidgets('600 px wide: child caps at the max content width', (
    tester,
  ) async {
    await pumpAt(tester, AppLayout.tabletBreakpoint, probe());
    expect(
      tester.getSize(find.byKey(childKey)).width,
      AppLayout.maxContentWidth,
    );
  });

  testWidgets('wide screen: the capped child stays centered', (tester) async {
    await pumpAt(tester, 834, probe());
    final left = tester.getTopLeft(find.byKey(childKey)).dx;
    expect(left, (834 - AppLayout.maxContentWidth) / 2);
  });

  testWidgets('fillHeight: the body child gets the full height', (
    tester,
  ) async {
    await pumpAt(tester, 834, probe());
    // 2532 physical at DPR 3 = 844 logical
    expect(tester.getSize(find.byKey(childKey)).height, 844);
  });

  testWidgets('fillHeight: false shrinks to the child natural height', (
    tester,
  ) async {
    await pumpAt(
      tester,
      834,
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              AppContentWidth(
                fillHeight: false,
                child: Container(key: childKey, height: 80, color: Colors.red),
              ),
            ],
          ),
        ),
      ),
    );
    final size = tester.getSize(find.byKey(childKey));
    expect(size.width, AppLayout.maxContentWidth);
    expect(size.height, 80);
    // the wrapper hugs the child instead of filling the screen
    expect(tester.getSize(find.byType(AppContentWidth)).height, 80);
  });
}
