import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/home_header.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(String address, {ValueListenable<CartSnapshot>? cart}) =>
    MaterialApp(
      localizationsDelegates: const [
        ...CatalogLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CatalogLocalizations.supportedLocales,
      home: Scaffold(
        body: HomeHeader(address: address, cartItemCount: 0, cart: cart),
      ),
    );

void main() {
  testWidgets('a known address shows under Deliver to', (tester) async {
    await tester.pumpWidget(_host('12 Main St'));
    expect(find.text('Deliver to'), findsOneWidget);
    expect(find.text('12 Main St'), findsOneWidget);
  });

  testWidgets('no address hides the Deliver to block', (tester) async {
    await tester.pumpWidget(_host(''));
    expect(find.text('Deliver to'), findsNothing);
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
