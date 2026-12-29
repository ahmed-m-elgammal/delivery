import 'package:cart/cart.dart';
import 'package:cart/src/domain/prep_close_in_cart.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// The confirm step is the last place a customer can be told that the kitchen
/// cannot cook this order before it shuts. It says so in one quiet line, with
/// the shop's own two numbers, and the order still goes through: Ali's rule
/// (29 Dec 2026) is warn, never refuse.
Vendor _vendor({
  String id = 'abu-tarek',
  int prep = 25,
  DateTime? closesAt,
  VendorStatus status = VendorStatus.open,
}) => Vendor(
  id: id,
  nameEn: 'Abu Tarek Restaurant',
  nameAr: 'مطعم أبو طارق',
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  etaMinMinutes: prep,
  etaMaxMinutes: prep,
  deliveryFeePiasters: 1500,
  status: status,
  hoursLineEn: 'Open 9:00 AM - 11:00 PM',
  hoursLineAr: 'مفتوح 9:00 ص - 11:00 م',
  categoriesEn: const ['Falafel'],
  categoriesAr: const ['فلافل'],
  fleet: DeliveryFleet.marketak,
  closesAt: closesAt,
);

CartVendorPart _part(Vendor vendor) => CartVendorPart(
  vendor: vendor,
  lines: [
    CartLine(
      product: FakeCatalogRepository.fixtureProduct('falafel'),
      quantity: 1,
    ),
  ],
);

InMemoryCartRepository _cart(List<Vendor> vendors) =>
    InMemoryCartRepository(seed: [for (final v in vendors) _part(v)]);

void main() {
  setUpAll(loadBrandFonts);

  const phone = Size(1170, 2532);
  final closing = DateTime(2026, 12, 26, 23, 0);
  final at = DateTime(2026, 12, 26, 22, 40);

  test('the shop this order is furthest from making is the one named', () {
    final cart = _cart([
      _vendor(id: 'fine', prep: 10, closesAt: closing),
      _vendor(id: 'late', prep: 25, closesAt: closing),
      _vendor(id: 'latest', prep: 30, closesAt: closing),
    ]);

    final late = prepPastCloseIn(cart.parts.value, at);

    expect(late?.prepMinutes, 30);
    expect(late?.minutesLeft, 20);
  });

  test('a cart whose kitchens all finish in time names nobody', () {
    final cart = _cart([_vendor(prep: 15, closesAt: closing)]);

    expect(prepPastCloseIn(cart.parts.value, at), isNull);
  });

  testWidgets('the confirm step says the kitchen cannot finish before close', (
    tester,
  ) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: phone,
      cart: _cart([_vendor(closesAt: closing)]),
      clock: () => at,
    );
    await walkToPayment(tester, const Locale('en'));

    expect(
      find.text('This shop needs 25 minutes and closes in 20 minutes'),
      findsOneWidget,
    );
  });

  testWidgets('the order still goes through with the line showing', (
    tester,
  ) async {
    final en = await CartLocalizations.delegate.load(const Locale('en'));
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: phone,
      cart: _cart([_vendor(closesAt: closing)]),
      clock: () => at,
    );
    await walkToPayment(tester, const Locale('en'));

    final confirm = find.textContaining(en.placeOrder('').split(' · ').first);
    expect(confirm, findsWidgets);

    await tester.tap(confirm.first);
    await tester.pumpAndSettle();

    final vm = tester.widget<CartScreen>(find.byType(CartScreen)).viewModel!;
    expect(vm.placedOrder, isNotNull);
  });

  testWidgets('a kitchen that finishes in time says nothing on the confirm', (
    tester,
  ) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: phone,
      cart: _cart([_vendor(prep: 15, closesAt: closing)]),
      clock: () => at,
    );
    await walkToPayment(tester, const Locale('en'));

    expect(find.textContaining('minutes and closes'), findsNothing);
  });

  testWidgets('a closed shop draws no line on the confirm', (tester) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: phone,
      cart: _cart([_vendor(closesAt: closing, status: VendorStatus.closed)]),
      clock: () => at,
    );
    await walkToPayment(tester, const Locale('en'));

    expect(find.textContaining('minutes and closes'), findsNothing);
  });

  testWidgets('Arabic says it in Arabic, with the same numbers', (
    tester,
  ) async {
    await pumpCart(
      tester,
      const Locale('ar'),
      empty: false,
      size: phone,
      cart: _cart([_vendor(closesAt: closing)]),
      clock: () => at,
    );
    await walkToPayment(tester, const Locale('ar'));

    expect(
      find.text('المحل محتاج 25 دقيقة ويقفل بعد 20 دقيقة'),
      findsOneWidget,
    );
  });

  testWidgets('a cart with no closing time draws no line and no blank', (
    tester,
  ) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: phone,
      cart: _cart([_vendor()]),
      clock: () => at,
    );
    await walkToPayment(tester, const Locale('en'));

    expect(find.textContaining('minutes and closes'), findsNothing);
  });
}
