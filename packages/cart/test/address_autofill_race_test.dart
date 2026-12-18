import 'dart:async';

import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:orders/orders.dart';

/// Two points, two lookups, and the answers landing out of order.
///
/// Confirm a pin, then confirm another while the first lookup is still open.
/// The first answer landing last must not put the first point's street under
/// the second pin: the pin is what the save sends as coordinates, so a street
/// and a point that disagree are what the rider would navigate by.
const _first = LocationFix(latitude: 31.1316, longitude: 33.8033);
const _second = LocationFix(latitude: 31.1402, longitude: 33.8111);

/// Answers by point, each answer released by the test, so two lookups can be
/// open at once and finish in either order.
class _TwoPoints implements ReverseGeocoder {
  final Map<String, Completer<void>> gates = {};
  final Map<String, GeocodedPlace> places = {};

  Completer<void> gate(String id) =>
      gates.putIfAbsent(id, () => Completer<void>());

  void release(String id) {
    if (!gate(id).isCompleted) gate(id).complete();
  }

  @override
  Future<GeocodedPlace?> at(LocationFix point) async {
    final id = '${point.latitude},${point.longitude}';
    await gate(id).future;
    return places[id];
  }
}

class _NoCorrections implements AddressCorrections {
  @override
  Future<String?> lineAt(LocationFix point) async => null;

  @override
  Future<void> remember(LocationFix point, String line) async {}
}

class _Fix implements LocationService {
  _Fix(this.point);

  final LocationFix? point;

  @override
  Future<LocationFix?> currentFix() async => point;

  @override
  Future<LocationFix?> lastKnownFix() async => point;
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
    saved.add({'line': line, 'phone': phone, 'latitude': latitude});
    return CustomerAddress(id: 'a1', line: line, phone: phone);
  }

  @override
  Future<CustomerAddress?> defaultAddress() async => null;

  @override
  Future<ProfileStatus> profileStatus() async =>
      const ProfileStatus(name: true, phone: true, address: false, complete: false);

  @override
  Future<ProfileStatus> saveProfile({String? name, String? phone}) async =>
      profileStatus();

  @override
  Future<String> placeOrder(PlaceOrderRequest request) async => 'order-1';

  @override
  Future<void> cancelOrder(String orderId, {String reason = ''}) async {}
}

void main() {
  test('a second point confirmed mid-lookup keeps its own street', () async {
    final geocoder = _TwoPoints();
    geocoder.places['31.1316,33.8033'] = const GeocodedPlace(road: 'شارع أ');
    geocoder.places['31.1402,33.8111'] = const GeocodedPlace(road: 'شارع ب');
    final vm = AddressViewModel(
      _Placement(),
      _Fix(_first),
      autofill: AddressAutofill(
        geocoder: geocoder,
        corrections: _NoCorrections(),
      ),
    );

    final first = vm.setPin(_first);
    await Future<void>.delayed(Duration.zero);
    final second = vm.setPin(_second);
    await Future<void>.delayed(Duration.zero);

    // the second answer lands first, the first lands last
    geocoder.release('31.1402,33.8111');
    await second;
    expect(vm.line, 'شارع ب');
    geocoder.release('31.1316,33.8033');
    await first;

    expect(
      vm.line,
      'شارع ب',
      reason: 'the stale answer must not put the first street under the second pin',
    );
    expect(
      vm.fix,
      _second,
      reason: 'the saved point is the one the customer confirmed',
    );
  });
}
