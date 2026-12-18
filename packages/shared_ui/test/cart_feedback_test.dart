import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'test_wrap.dart';

/// Scale the badge is currently drawn at (the outer ScaleTransition).
double _badgeScale(WidgetTester tester) {
  final transition = tester.widget<ScaleTransition>(
    find
        .descendant(
          of: find.byType(AppBadge),
          matching: find.byType(ScaleTransition),
        )
        .first,
  );
  return transition.scale.value;
}

Widget _badged(int count) => wrapForTest(
  AppBadge(
    count: count,
    child: const Icon(Icons.shopping_cart),
  ),
);

void main() {
  tearDown(AppMotion.turnOnForTests);

  testWidgets('a badge bumps when its count changes, then settles', (
    tester,
  ) async {
    await tester.pumpWidget(_badged(1));
    await tester.pumpAndSettle();
    expect(_badgeScale(tester), 1.0);

    await tester.pumpWidget(_badged(2));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(_badgeScale(tester), greaterThan(1.0));

    await tester.pumpAndSettle();
    expect(_badgeScale(tester), 1.0);
  });

  testWidgets('an unchanged count does not bump', (tester) async {
    await tester.pumpWidget(_badged(2));
    await tester.pumpAndSettle();

    await tester.pumpWidget(_badged(2));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(_badgeScale(tester), 1.0);
  });

  testWidgets('motion off keeps the badge still', (tester) async {
    AppMotion.turnOffForTests();
    await tester.pumpWidget(_badged(1));
    await tester.pumpAndSettle();

    await tester.pumpWidget(_badged(2));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(_badgeScale(tester), 1.0);
  });

  testWidgets('the stepper shows the new number and drops the old one', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrapForTest(
        QuantityStepper(value: 2, valueLabel: '2', decreaseLabel: 'Remove one', increaseLabel: 'Add another', onChanged: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);

    await tester.pumpWidget(
      wrapForTest(
        QuantityStepper(value: 3, valueLabel: '3', decreaseLabel: 'Remove one', increaseLabel: 'Add another', onChanged: (_) {}),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    // mid-morph both are on screen, the new one fading in over the old
    expect(find.text('3'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);
    expect(find.text('2'), findsNothing);
  });

  testWidgets('the stepper still ticks with motion off', (tester) async {
    AppMotion.turnOffForTests();
    await tester.pumpWidget(
      wrapForTest(
        QuantityStepper(value: 2, valueLabel: '2', decreaseLabel: 'Remove one', increaseLabel: 'Add another', onChanged: (_) {}),
      ),
    );
    await tester.pumpWidget(
      wrapForTest(
        QuantityStepper(value: 5, valueLabel: '5', decreaseLabel: 'Remove one', increaseLabel: 'Add another', onChanged: (_) {}),
      ),
    );
    await tester.pump();
    expect(find.text('5'), findsOneWidget);
    expect(find.text('2'), findsNothing);
  });
}
