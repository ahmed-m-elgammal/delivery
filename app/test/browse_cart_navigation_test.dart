import 'dart:async';

import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/features/customer/home_wiring.dart';
import 'package:mobile/l10n/app_localizations.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:profile/profile.dart';
import 'package:profile/profile_testing.dart';
import 'package:promo/promo_testing.dart';
import 'package:settings/settings.dart';
import 'package:settings/settings_testing.dart';
import 'package:shared_ui/shared_ui.dart';

class _DelayedAddressRead extends InMemoryAddressRepository {
  Completer<List<SavedAddress>>? pending;
  int heldReads = 0;

  @override
  Future<List<SavedAddress>> fetch() {
    final response = pending;
    if (response == null) return super.fetch();
    heldReads++;
    return response.future;
  }
}

/// Signals a configured checkout so the cart route awaits its address read.
/// No order or address mutation should be attempted in this test.
class _ConfiguredCheckout implements OrderPlacement {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'double tap on Search opens one cart and Browse returns to Search',
    (tester) async {
      final addresses = _DelayedAddressRead();
      final wiring = CustomerHomeWiring(
        catalog: const FakeCatalogRepository(),
        dishSearch: const FakeDishSearchRepository(),
        orders: InMemoryOrdersRepository(),
        cart: InMemoryCartRepository(),
        itemPricing: null,
        settings: InMemorySettingsRepository(),
        addresses: addresses,
        login: () => const SizedBox(),
        tracking: () => const SizedBox(),
        promo: const FakePromoRepository(),
        reorderLimits: ReorderLimits.oneVendor,
        onOpenOrder: (_) {},
        homeCache: const PrefsHomeCache(),
        orderPlacement: _ConfiguredCheckout(),
      );
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            ...CatalogLocalizations.localizationsDelegates,
            ...CartLocalizations.localizationsDelegates,
            ...OrdersLocalizations.localizationsDelegates,
            ...LocationLocalizations.localizationsDelegates,
            ...ProfileLocalizations.localizationsDelegates,
            ...SettingsLocalizations.localizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) =>
                customerHome(context, isGuest: false, w: wiring),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(HomeScreen));
      final l10n = CatalogLocalizations.of(context);
      await tester.tap(find.text(l10n.searchHint));
      await tester.pumpAndSettle();
      expect(find.byType(SearchScreen), findsOneWidget);
      final response = addresses.pending = Completer<List<SavedAddress>>();
      final cartButton = find.byType(AppCartButton);
      await tester.tap(cartButton);
      await tester.tap(cartButton);
      expect(addresses.heldReads, 1);
      response.complete([]);
      await tester.pumpAndSettle();
      expect(find.byType(CartScreen), findsOneWidget);
      await tester.tap(find.text('Browse vendors'));
      await tester.pumpAndSettle();
      expect(find.byType(CartScreen), findsNothing);
      expect(find.byType(SearchScreen), findsOneWidget);
      addresses.pending = null;
      await tester.tap(cartButton);
      await tester.pumpAndSettle();
      expect(find.byType(CartScreen), findsOneWidget);
    },
  );
}
