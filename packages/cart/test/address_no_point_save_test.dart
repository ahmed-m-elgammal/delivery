import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

/// The whole way from the map to a saved address with no point on it.
///
/// 0175 made the point optional: a customer who will not or cannot give one
/// still gets an address, and the rider's card says there is no pin and to call
/// on arrival. The picker's "Type the address instead" is the button that
/// reaches that path, and these follow it all the way to the writer: out of the
/// picker, into the form, through save, with a null point and never a point the
/// app made up.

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
    saved.add({
      'line': line,
      'phone': phone,
      'latitude': latitude,
      'longitude': longitude,
    });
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

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('out of the picker, a typed address saves with no point', (
    tester,
  ) async {
    final placement = _Placement();
    CustomerAddress? popped;
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CartLocalizations.localizationsDelegates,
          ...LocationLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CartLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              popped = await Navigator.of(context).push<CustomerAddress>(
                MaterialPageRoute<CustomerAddress>(
                  builder: (_) => AddressScreen(
                    placement: placement,
                    locationService: _NoFix(),
                  ),
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '12 Nile street');
    await tester.enterText(find.byType(TextField).at(1), '01000000001');
    await tester.pumpAndSettle();

    // the map, and the way out of it: this build carries no map file, which is
    // the same door the typed path has always used
    await tester.tap(find.text('Choose on map'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Type the address instead'));
    await tester.pumpAndSettle();

    // back on the form, the typed address is the whole address
    expect(find.text('12 Nile street'), findsOneWidget);
    await tester.tap(find.text('Save address'));
    await tester.pumpAndSettle();

    expect(placement.saved, hasLength(1));
    expect(placement.saved.single['line'], '12 Nile street');
    expect(placement.saved.single['phone'], '01000000001');
    expect(
      placement.saved.single['latitude'],
      isNull,
      reason: 'no point was given, so none may be sent',
    );
    expect(placement.saved.single['longitude'], isNull);
    // and the save is complete: the screen hands the address back to checkout
    expect(popped?.id, 'a1');
  });
}
