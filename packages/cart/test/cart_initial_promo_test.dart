import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';

/// A code picked on a home promo (tasks 5.3) is applied when the cart
/// opens, through the same validation as a typed code.
void main() {
  testWidgets('initialPromoCode is applied on open', (tester) async {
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
          cartRepository: InMemoryCartRepository.fixture(),
          promoRepository: const FakePromoRepository(),
          ordersRepository: InMemoryOrdersRepository(),
          addressLine: 'El Salam St',
          etaLine: '8 min',
          initialPromoCode: 'JAYLAK20',
        ),
      ),
    );
    // the fake validation lands after its short delay
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    // the applied row shows the code with its remove button
    expect(find.text('JAYLAK20', skipOffstage: false), findsOneWidget);
    expect(find.byIcon(Icons.close, skipOffstage: false), findsOneWidget);
  });
}
