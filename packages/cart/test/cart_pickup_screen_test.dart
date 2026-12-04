import 'package:cart/src/presentation/widgets/deliver_to_card.dart';
import 'package:cart/src/presentation/widgets/pickup_point_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'cart_test_pump.dart';

/// The pickup choice on checkout: what the customer sees and what leaves the
/// screen when they collect instead of having the order delivered.
void main() {
  testWidgets('choosing pickup shows the branch and hides the address', (
    tester,
  ) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: const Size(1170, 4200),
    );

    // delivered: the address card is there, the branch is not
    expect(find.byType(DeliverToCard), findsOneWidget);
    expect(find.byType(PickupPointCard), findsNothing);

    await tester.tap(find.text('Pickup'));
    await tester.pumpAndSettle();

    // collected: the branch and its street replace the delivery address
    expect(find.byType(DeliverToCard), findsNothing);
    expect(find.byType(PickupPointCard), findsOneWidget);
    expect(find.text('فرع المهندسين'), findsOneWidget);
    expect(find.text('٥ شارع سوريا، المهندسين، الجيزة'), findsOneWidget);
  });

  testWidgets('a pickup order has no delivery row in the breakdown', (
    tester,
  ) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: const Size(1170, 4200),
    );
    // the choice and the fee row both read "Delivery" while it is delivered
    expect(find.text('Delivery'), findsNWidgets(2));

    await tester.tap(find.text('Pickup'));
    await tester.pumpAndSettle();

    // "Delivery" was both the choice and the fee row: only the choice is left
    expect(find.text('Delivery'), findsOneWidget);
    expect(find.text('Items'), findsOneWidget);
  });
}
