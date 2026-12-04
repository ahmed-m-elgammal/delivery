import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// Address screen and the no-address routing state, EN and AR, phone width
/// with real fonts and the brand theme: the screenshots that go to Ali.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> addressPreview(
    WidgetTester tester,
    Locale locale,
    String name, {
    Size size = const Size(1170, 2532),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CartLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CartLocalizations.supportedLocales,
        home: AddressScreen(
          placement: _Placement(),
          locationService: _FixedLocationService(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('address screen English', (tester) async {
    await addressPreview(tester, const Locale('en'), 'address_en');
  });

  testWidgets('address screen Arabic', (tester) async {
    await addressPreview(tester, const Locale('ar'), 'address_ar');
  });

  Future<void> noAddressPreview(
    WidgetTester tester,
    Locale locale,
    String name,
  ) async {
    await pumpCart(
      tester,
      locale,
      empty: false,
      size: const Size(1170, 4200),
      place: true,
      noAddress: true,
      placement: _Placement(),
      locationService: _FixedLocationService(),
    );
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('cart routed to the address screen English', (tester) async {
    await noAddressPreview(tester, const Locale('en'), 'cart_no_address_en');
  });

  testWidgets('cart routed to the address screen Arabic', (tester) async {
    await noAddressPreview(tester, const Locale('ar'), 'cart_no_address_ar');
  });
}

/// Saves the address the screen sends; nothing to assert in a preview.
class _Placement implements OrderPlacement {
  @override
  Future<CustomerAddress> addAddress({
    required String line,
    required String phone,
    required double latitude,
    required double longitude,
    String? label,
  }) async => CustomerAddress(id: 'a1', line: line, phone: phone);

  @override
  Future<CustomerAddress?> defaultAddress() async => null;

  @override
  Future<String> placeOrder(PlaceOrderRequest request) async => 'order-1';

  @override
  Future<void> cancelOrder(String orderId, {String reason = ''}) async {}
}

/// A device that answers with a Cairo point.
class _FixedLocationService implements LocationService {
  @override
  Future<LocationFix?> currentFix() async =>
      const LocationFix(latitude: 30.0444, longitude: 31.2357);
}
