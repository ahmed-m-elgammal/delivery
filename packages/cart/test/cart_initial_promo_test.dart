import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';

import 'cart_quote_fake.dart';
import 'cart_test_pump.dart';

/// A code picked on a home promo (tasks 5.3) is applied when the cart
/// opens, through the same validation as a typed code.
Future<void> pumpCart(WidgetTester tester, String code) async {
  final cart = InMemoryCartRepository.fixture();
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: const [
        ...CartLocalizations.localizationsDelegates,
        ...CatalogLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CartLocalizations.supportedLocales,
      home: CartScreen(
        cartRepository: cart,
        promoRepository: const FakePromoRepository(),
        ordersRepository: InMemoryOrdersRepository(),
        quoteSource: FixtureQuoteSource(cart),
        addressLine: 'El Salam St',
        etaLine: '8 min',
        initialPromoCode: code,
      ),
    ),
  );
  // the fake validation lands after its short delay
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('initialPromoCode is applied on open', (tester) async {
    await pumpCart(tester, 'JAYLAK20');
    await walkToPayment(tester, const Locale('en'));
    // the applied row shows the code with its remove button
    expect(find.text('JAYLAK20', skipOffstage: false), findsOneWidget);
    expect(
      find.byIcon(Icons.close_rounded, skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('a bad initialPromoCode shows the invalid error', (tester) async {
    await pumpCart(tester, 'NOPE');
    await walkToPayment(tester, const Locale('en'));
    // same error a typed bad code gets: the fake backend's own reason for a
    // code that does not exist, and no applied row
    expect(
      find.textContaining("doesn't exist", skipOffstage: false),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.close_rounded, skipOffstage: false), findsNothing);
  });
}
