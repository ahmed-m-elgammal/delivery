import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/home_header.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(
  String address, {
  ValueListenable<CartSnapshot>? cart,
  VoidCallback? onAddressTap,
}) => MaterialApp(
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: Scaffold(
    body: HomeHeader(
      address: address,
      cartItemCount: 0,
      cart: cart,
      onAddressTap: onAddressTap,
    ),
  ),
);

void main() {
  testWidgets('a known address shows under Deliver to', (tester) async {
    await tester.pumpWidget(_host('12 Main St'));
    expect(find.text('Deliver to'), findsOneWidget);
    expect(find.text('12 Main St'), findsOneWidget);
  });

  // Ali 84150019 point 1: the address is the selector the rest of the screen
  // is priced against, so a customer with none is asked for one instead of
  // seeing an empty corner.
  testWidgets('no address asks the customer to choose one', (tester) async {
    await tester.pumpWidget(_host('', onAddressTap: () {}));
    expect(find.text('Deliver to'), findsOneWidget);
    expect(find.text('Choose address'), findsOneWidget);
  });

  testWidgets('tapping the block opens the address picker', (tester) async {
    var opened = 0;
    await tester.pumpWidget(_host('12 Main St', onAddressTap: () => opened++));
    await tester.tap(find.text('12 Main St'));
    await tester.pump();

    expect(opened, 1);
  });

  testWidgets('with no address book the block is a plain label', (
    tester,
  ) async {
    await tester.pumpWidget(_host('12 Main St'));

    expect(
      find.ancestor(
        of: find.text('12 Main St'),
        matching: find.byType(InkWell),
      ),
      findsNothing,
    );
  });

  testWidgets('the badge follows the live cart, never a zero', (tester) async {
    final cart = ValueNotifier<CartSnapshot>(
      const CartSnapshot(itemCount: 0, totalPiasters: 0),
    );
    addTearDown(cart.dispose);
    await tester.pumpWidget(_host('12 Main St', cart: cart));
    expect(find.text('0'), findsNothing);
    cart.value = const CartSnapshot(itemCount: 3, totalPiasters: 9000);
    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);
    // a cart re-read that drops to nothing takes the badge away
    cart.value = const CartSnapshot(itemCount: 0, totalPiasters: 0);
    await tester.pumpAndSettle();
    expect(find.text('3'), findsNothing);
  });
}
