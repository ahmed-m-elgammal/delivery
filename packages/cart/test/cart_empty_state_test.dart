import 'dart:async';

import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';
import 'package:shared_ui/shared_ui.dart';

class _PendingMenu extends FakeCatalogRepository {
  final response = Completer<VendorPageData>();

  @override
  Future<VendorPageData> fetchVendor(String vendorId) => response.future;
}

Future<void> _open(
  WidgetTester tester,
  InMemoryCartRepository cart, {
  CatalogRepository? menu,
  VoidCallback? onBrowse,
}) => tester.pumpWidget(
  MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: CartLocalizations.localizationsDelegates,
    supportedLocales: CartLocalizations.supportedLocales,
    home: CartScreen(
      cartRepository: cart,
      promoRepository: const FakePromoRepository(),
      ordersRepository: InMemoryOrdersRepository(),
      addressLine: '',
      etaLine: null,
      catalog: menu,
      onBrowseVendors: onBrowse,
    ),
  ),
);

void main() {
  testWidgets('cart has the shared empty state and a Browse action', (
    tester,
  ) async {
    var browsed = false;
    await _open(
      tester,
      InMemoryCartRepository(),
      onBrowse: () => browsed = true,
    );
    expect(find.byType(AppEmptyState), findsOneWidget);
    await tester.tap(find.text('Browse vendors'));
    expect(browsed, isTrue);
  });

  testWidgets('pending and failed menu reads do not empty an actual cart', (
    tester,
  ) async {
    final cart = InMemoryCartRepository.fixture();
    final menu = _PendingMenu();
    tester.view.physicalSize = const Size(800, 1240);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _open(tester, cart, menu: menu);
    expect(find.byType(AppEmptyState), findsNothing);
    final screen = tester.element(find.byType(CartScreen));
    final checking = CartLocalizations.of(screen).cartCheckingAvailability;
    expect(find.text(checking), findsOneWidget);
    menu.response.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(find.byType(AppEmptyState), findsNothing);
    expect(find.text(checking), findsNothing);
    expect(cart.cart.value.itemCount, greaterThan(0));
  });
}
