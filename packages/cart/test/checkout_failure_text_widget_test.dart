import 'package:cart/cart.dart';
import 'package:orders/orders.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// The same refusal map, drawn on the cart screen: the code the backend sends
/// turned into the line the customer reads, on the screen they place from.
class _Book implements AddressBook {
  @override
  Future<List<CustomerAddress>> addresses() async => const [
    CustomerAddress(id: 'a1', line: '12 Nile St, Giza', phone: '01000000001'),
  ];
}

void main() {
  setUpAll(loadBrandFonts);
  Future<CartLocalizations> load(String code) =>
      CartLocalizations.delegate.load(Locale(code));
  testWidgets('an already-applied promo refusal shows its own line', (
    tester,
  ) async {
    final en = await load('en');
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: const Size(1170, 4200),
      place: true,
      addressBook: _Book(),
      failureCode: 'place_order:promo_already_applied',
    );
    await walkToPayment(tester, const Locale('en'));
    expect(find.text(en.promoErrorAlreadyApplied), findsOneWidget);
    expect(find.text(en.promoErrorInvalid), findsNothing);
    expect(find.text(en.orderPlaceFailed), findsNothing);
  });

  testWidgets('a vendor_busy refusal shows its line on the cart', (
    tester,
  ) async {
    final en = await load('en');
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: const Size(1170, 4200),
      place: true,
      addressBook: _Book(),
      failureCode: 'place_order:vendor_busy',
    );
    await walkToPayment(tester, const Locale('en'));
    expect(find.text(en.orderErrorVendorBusy), findsOneWidget);
    expect(find.text(en.orderPlaceFailed), findsNothing);
  });

  testWidgets('an item_unavailable refusal shows its line on the cart', (
    tester,
  ) async {
    final en = await load('en');
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: const Size(1170, 4200),
      place: true,
      addressBook: _Book(),
      failureCode: 'place_order:item_unavailable',
    );
    await walkToPayment(tester, const Locale('en'));
    expect(find.text(en.orderErrorItemUnavailable), findsOneWidget);
    expect(find.text(en.orderPlaceFailed), findsNothing);
  });

  testWidgets('a vendor_busy refusal shows its Arabic line on the cart', (
    tester,
  ) async {
    final ar = await load('ar');
    await pumpCart(
      tester,
      const Locale('ar'),
      empty: false,
      size: const Size(1170, 4200),
      place: true,
      addressBook: _Book(),
      failureCode: 'place_order:vendor_busy',
    );
    await walkToPayment(tester, const Locale('ar'));
    expect(find.text(ar.orderErrorVendorBusy), findsOneWidget);
  });
}
