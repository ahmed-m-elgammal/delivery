import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// A device that gives no fix: the permission was refused, location is off, or
/// there is no signal. 0175 is about this customer, who used to have nowhere to
/// go from the address form.
class _NoFix implements LocationService {
  @override
  Future<LocationFix?> currentFix() async => null;

  @override
  Future<LocationFix?> lastKnownFix() async => null;
}

class _Placement implements OrderPlacement {
  final List<Map<String, Object?>> saved = [];

  @override
  Future<CustomerAddress> addAddress({
    required String line,
    required String phone,
    double? latitude,
    double? longitude,
    String? label,
    String? floor,
    String? apartment,
    String? landmark,
    String? note,
  }) async {
    saved.add({'line': line, 'latitude': latitude, 'longitude': longitude});
    return CustomerAddress(id: 'a1', line: line, phone: phone);
  }

  @override
  Future<CustomerAddress?> defaultAddress() async => null;

  @override
  Future<ProfileStatus> profileStatus() async => const ProfileStatus(
    name: true,
    phone: true,
    address: false,
    complete: false,
  );

  @override
  Future<ProfileStatus> saveProfile({String? name, String? phone}) async =>
      profileStatus();

  @override
  Future<String> placeOrder(PlaceOrderRequest request) async => 'order-1';

  @override
  Future<void> cancelOrder(String orderId, {String reason = ''}) async {}
}

/// The typed address is the exception that saves (0175), and the form says what
/// it costs before the customer taps save: a rider with no pin drives to a
/// phone call instead of a door.
void main() {
  setUpAll(loadBrandFonts);

  testWidgets('a typed address with no fix saves and says what it costs', (
    tester,
  ) async {
    final placement = _Placement();
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CartLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CartLocalizations.supportedLocales,
        home: AddressScreen(
          placement: placement,
          locationService: _NoFix(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // the line is the address; nothing else is required of the customer
    await tester.enterText(find.byType(TextField).first, '12 Nile street');
    await tester.enterText(find.byType(TextField).at(1), '01000000001');
    await tester.pumpAndSettle();

    expect(
      find.text(
        "No map point on this address. The rider can't route to your door and "
        'will call you when they arrive.',
      ),
      findsOneWidget,
    );

    // the save is open, and what it sends is the view model's own test: null
    // coordinates, never a point the app made up
    final save = tester.widget<AppButton>(find.byType(AppButton).last);
    expect(save.onPressed, isNotNull, reason: 'the save is open without a fix');
    expect(placement.saved, isEmpty);
  });

  testWidgets('the pin is still the normal path and turns the note off', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CartLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CartLocalizations.supportedLocales,
        home: AddressScreen(
          placement: _Placement(),
          locationService: _Fixes(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '12 Nile street');
    await tester.enterText(find.byType(TextField).at(1), '01000000001');
    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();

    // a point exists, so there is nothing to warn about
    expect(find.text('Location found'), findsOneWidget);
    expect(find.textContaining('No map point'), findsNothing);
  });
}

class _Fixes implements LocationService {
  @override
  Future<LocationFix?> currentFix() async =>
      const LocationFix(latitude: 31.04, longitude: 31.23);

  @override
  Future<LocationFix?> lastKnownFix() async => null;
}
