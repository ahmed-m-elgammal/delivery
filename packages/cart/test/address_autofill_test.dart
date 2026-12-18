import 'dart:async';

import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:orders/orders.dart';

/// The address fills itself from where the customer is, and only with what a
/// coordinate can know: the street. Never the phone, the floor, the apartment,
/// a landmark, a note or the label - those are the customer's, and the point of
/// these tests is that a later change cannot start inventing them.
///
/// It fills from the cheapest source that knows something: a correction the
/// customer made at this spot, then an address they already saved within forty
/// metres, and only then a geocoder.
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

class _Book implements AddressBook {
  _Book(this._saved);

  final List<CustomerAddress> _saved;

  @override
  Future<List<CustomerAddress>> addresses() async => _saved;
}

class _Corrections implements AddressCorrections {
  final Map<String, String> kept = {};

  @override
  Future<String?> lineAt(LocationFix point) async => kept[addressCell(point)];

  @override
  Future<void> remember(LocationFix point, String line) async {
    kept[addressCell(point)] = line;
  }
}

class _Geocoder implements ReverseGeocoder {
  _Geocoder(this.place, {this.failure});

  final GeocodedPlace? place;
  final Object? failure;
  int asked = 0;
  Completer<void>? gate;

  @override
  Future<GeocodedPlace?> at(LocationFix point) async {
    asked++;
    if (gate != null) await gate!.future;
    if (failure != null) throw failure!;
    return place;
  }
}

const _arish = LocationFix(latitude: 31.1316, longitude: 33.8033);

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

const _first = LocationFix(latitude: 31.1316, longitude: 33.8033);
const _second = LocationFix(latitude: 31.1402, longitude: 33.8111);


void main() {
  AddressViewModel viewModel(
    ReverseGeocoder geocoder, {
    LocationFix? fix = _arish,
    AddressBook? book,
    AddressCorrections? corrections,
  }) => AddressViewModel(
    _Placement(),
    _Fix(fix),
    autofill: AddressAutofill(
      geocoder: geocoder,
      corrections: corrections ?? _Corrections(),
    ),
    book: book,
  );

  test('the street fills in, and nothing else does', () async {
    final geocoder = _Geocoder(
      const GeocodedPlace(road: 'شارع الساحه', houseNumber: '12', area: 'الساحة'),
    );
    final vm = viewModel(geocoder);

    await vm.useMyLocation();

    expect(vm.line, '12 شارع الساحه');
    expect(vm.filledLine, '12 شارع الساحه');
    expect(vm.label, isEmpty, reason: 'the label is the customer\'s Home or Work');
    expect(vm.phone, isEmpty);
    expect(vm.floor, isEmpty);
    expect(vm.apartment, isEmpty);
    expect(vm.landmark, isEmpty);
    expect(vm.note, isEmpty);
    expect(vm.fix, _arish, reason: 'the point is still the point');
    expect(vm.cityOnly, isFalse);
  });

  test('a line the customer typed is never overwritten', () async {
    final geocoder = _Geocoder(const GeocodedPlace(road: 'شارع اسيوط'));
    final vm = viewModel(geocoder);

    vm.setLine('بيت 4');
    await vm.useMyLocation();

    expect(vm.line, 'بيت 4');
    expect(vm.filledLine, isNull);
    expect(geocoder.asked, 0, reason: 'no point asking a question already answered');
  });

  test('typing while the lookup is in flight wins', () async {
    final geocoder = _Geocoder(const GeocodedPlace(road: 'شارع اسيوط'))
      ..gate = Completer<void>();
    final vm = viewModel(geocoder);

    final pending = vm.useMyLocation();
    vm.setLine('بيت 4');
    geocoder.gate!.complete();
    await pending;

    expect(vm.line, 'بيت 4');
    expect(vm.filledLine, isNull);
  });

  test('a city with no street fills nothing, says so, and keeps the point', () async {
    // the common answer in Arish: the town, no street named
    final geocoder = _Geocoder(const GeocodedPlace(city: 'Arish'));
    final vm = viewModel(geocoder);

    await vm.useMyLocation();

    expect(vm.line, isEmpty, reason: 'a city is not a street');
    expect(vm.filledLine, isNull);
    expect(vm.cityOnly, isTrue, reason: 'the form says the town is all it found');
    expect(vm.fix, _arish, reason: 'the point is saved even with no street');
    expect(vm.canSave, isFalse, reason: 'the customer still types the street');
  });

  test('nothing at all fills nothing and says nothing', () async {
    final geocoder = _Geocoder(null);
    final vm = viewModel(geocoder);

    await vm.useMyLocation();

    expect(vm.line, isEmpty);
    expect(vm.cityOnly, isFalse, reason: 'no lookup, nothing to explain');
  });

  test('a geocoder that fails changes nothing and shows nothing', () async {
    final geocoder = _Geocoder(null, failure: StateError('down'));
    final vm = viewModel(geocoder);

    await vm.useMyLocation();

    expect(vm.line, isEmpty);
    expect(vm.filledLine, isNull);
    expect(vm.failureCode, isNull, reason: 'no error reaches the form');
    expect(vm.fix, _arish);
  });

  test('no device fix means no lookup is asked for', () async {
    final geocoder = _Geocoder(const GeocodedPlace(road: 'شارع اسيوط'));
    final vm = viewModel(geocoder, fix: null);

    await vm.useMyLocation();

    expect(vm.locationMissing, isTrue);
    expect(geocoder.asked, 0);
    expect(vm.line, isEmpty);
  });

  test('a pin from the map fills the street too', () async {
    final geocoder = _Geocoder(const GeocodedPlace(road: 'شارع 23 يوليو'));
    final vm = viewModel(geocoder);

    await vm.setPin(const LocationFix(latitude: 31.14, longitude: 33.79));

    expect(vm.line, 'شارع 23 يوليو');
    expect(vm.fix?.latitude, 31.14);
  });

  test('a saved address at this door fills it, and asks nobody', () async {
    // the second order to a building: the customer already described it
    final geocoder = _Geocoder(null);
    final vm = viewModel(
      geocoder,
      book: _Book(const [
        CustomerAddress(
          id: 'a1',
          line: 'شارع الساحه 12، الدور 3، شقة 5',
          phone: '01000000000',
          latitude: 31.13165,
          longitude: 33.80331,
        ),
      ]),
    );

    await vm.useMyLocation();

    expect(vm.line, 'شارع الساحه 12، الدور 3، شقة 5');
    expect(geocoder.asked, 0, reason: 'a saved address costs no provider call');
    expect(vm.floor, isEmpty, reason: 'the flat stays the customer\'s to type');
  });

  test('a saved address across the street is not this door', () async {
    final geocoder = _Geocoder(const GeocodedPlace(road: 'شارع اسيوط'));
    final vm = viewModel(
      geocoder,
      book: _Book(const [
        CustomerAddress(
          id: 'a1',
          line: 'مكان تاني',
          phone: '01000000000',
          latitude: 31.1325,
          longitude: 33.8033,
        ),
      ]),
    );

    await vm.useMyLocation();

    expect(vm.line, 'شارع اسيوط');
    expect(geocoder.asked, 1, reason: 'a hundred metres away is another door');
  });

  test('a line the customer corrected here beats the map, and is kept', () async {
    final corrections = _Corrections()
      ..kept[addressCell(_arish)] = 'شارع الساحه، بعد مسجد النور';
    final geocoder = _Geocoder(const GeocodedPlace(road: 'شارع غلط'));
    final vm = viewModel(geocoder, corrections: corrections);

    await vm.useMyLocation();

    expect(vm.line, 'شارع الساحه، بعد مسجد النور');
    expect(geocoder.asked, 0, reason: 'the same spot is not asked twice');
  });

  test('saving a corrected line keeps it for the spot', () async {
    final corrections = _Corrections();
    final geocoder = _Geocoder(const GeocodedPlace(road: 'شارع غلط'));
    final vm = viewModel(geocoder, corrections: corrections);

    await vm.useMyLocation();
    expect(vm.line, 'شارع غلط');
    vm.setLine('شارع الساحه');
    vm.setPhone('01000000000');
    await vm.save();

    expect(corrections.kept[addressCell(_arish)], 'شارع الساحه');
  });

  test('a build with the switch off fills nothing', () async {
    final vm = AddressViewModel(_Placement(), _Fix(_arish));

    await vm.useMyLocation();

    expect(vm.fix, _arish, reason: 'the point is saved without any autofill');
    expect(vm.line, isEmpty);
    expect(vm.cityOnly, isFalse);
  });

}
