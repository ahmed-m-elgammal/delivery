import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:orders/orders.dart';

class _Location implements LocationService {
  _Location(this.fix);

  final LocationFix? fix;
  int calls = 0;

  @override
  Future<LocationFix?> currentFix() async {
    calls++;
    return fix;
  }
}

class _Placement implements OrderPlacement {
  final List<Map<String, Object?>> saved = [];
  OrderFailure? failure;

  @override
  Future<CustomerAddress> addAddress({
    required String line,
    required String phone,
    required double latitude,
    required double longitude,
    String? label,
    String? floor,
    String? apartment,
    String? landmark,
    String? note,
  }) async {
    if (failure != null) throw failure!;
    saved.add({
      'line': line,
      'phone': phone,
      'latitude': latitude,
      'longitude': longitude,
      'label': label,
    });
    return CustomerAddress(id: 'a1', line: line, phone: phone);
  }

  @override
  Future<ProfileStatus> profileStatus() async => const ProfileStatus(
    name: true,
    phone: true,
    address: true,
    complete: true,
  );

  @override
  Future<ProfileStatus> saveProfile({String? name, String? phone}) async =>
      profileStatus();

  @override
  Future<CustomerAddress?> defaultAddress() async => null;

  @override
  Future<String> placeOrder(PlaceOrderRequest request) async => 'order-1';

  @override
  Future<void> cancelOrder(String orderId, {String reason = ''}) async {}
}

void main() {
  test('nothing can be saved until the form and the fix are there', () async {
    final vm = AddressViewModel(_Placement(), _Location(null));
    addTearDown(vm.dispose);
    expect(vm.canSave, isFalse);

    vm.setLine('12 Nile street');
    vm.setPhone('01000000001');
    expect(vm.canSave, isFalse, reason: 'no location yet');

    await vm.useMyLocation();
    expect(vm.canSave, isFalse, reason: 'the device gave no fix');
    expect(vm.locationMissing, isTrue);
  });

  test(
    'a fix makes the form savable and says the location was found',
    () async {
      final location = _Location(
        const LocationFix(latitude: 31.04, longitude: 31.23),
      );
      final vm = AddressViewModel(_Placement(), location);
      addTearDown(vm.dispose);
      vm.setLine('12 Nile street');
      vm.setPhone('01000000001');

      await vm.useMyLocation();

      expect(location.calls, 1);
      expect(vm.fix?.latitude, 31.04);
      expect(vm.locationMissing, isFalse);
      expect(vm.canSave, isTrue);
    },
  );

  test('a line that cannot be an address keeps the button off', () async {
    final vm = AddressViewModel(
      _Placement(),
      _Location(const LocationFix(latitude: 31.04, longitude: 31.23)),
    );
    addTearDown(vm.dispose);
    vm.setPhone('01000000001');
    await vm.useMyLocation();

    vm.setLine('25-');
    expect(vm.canSave, isFalse, reason: 'digits and a dash are not an address');

    vm.setLine('ش 9');
    expect(vm.canSave, isTrue, reason: 'a short real address still saves');
  });

  test('a (0, 0) fix is not a location', () async {
    final vm = AddressViewModel(
      _Placement(),
      _Location(const LocationFix(latitude: 0, longitude: 0)),
    );
    addTearDown(vm.dispose);
    vm.setLine('12 Nile street');
    vm.setPhone('01000000001');

    await vm.useMyLocation();

    expect(vm.fix, isNull);
    expect(vm.locationMissing, isTrue);
    expect(vm.canSave, isFalse);
  });

  test('saving sends the coordinates the device gave, never a point the app '
      'built', () async {
    final placement = _Placement();
    final vm = AddressViewModel(
      placement,
      _Location(const LocationFix(latitude: 31.04, longitude: 31.23)),
    );
    addTearDown(vm.dispose);
    vm.setLine('  12 Nile street  ');
    vm.setPhone(' 01000000001 ');
    vm.setLabel('home');
    await vm.useMyLocation();

    await vm.save();

    expect(placement.saved.single, {
      'line': '12 Nile street',
      'phone': '01000000001',
      'latitude': 31.04,
      'longitude': 31.23,
      'label': 'home',
    });
    expect(vm.saved?.id, 'a1');
    expect(vm.failureCode, isNull);
  });

  test('a blank label is sent as no label', () async {
    final placement = _Placement();
    final vm = AddressViewModel(
      placement,
      _Location(const LocationFix(latitude: 31.04, longitude: 31.23)),
    );
    addTearDown(vm.dispose);
    vm.setLine('12 Nile street');
    vm.setPhone('01000000001');
    vm.setLabel('   ');
    await vm.useMyLocation();

    await vm.save();

    expect(placement.saved.single['label'], isNull);
  });

  test('a refused save keeps the backend code', () async {
    final placement = _Placement()
      ..failure = const OrderFailure('add_address:invalid_phone');
    final vm = AddressViewModel(
      placement,
      _Location(const LocationFix(latitude: 31.04, longitude: 31.23)),
    );
    addTearDown(vm.dispose);
    vm.setLine('12 Nile street');
    vm.setPhone('123');
    await vm.useMyLocation();

    await vm.save();

    expect(vm.failureCode, 'add_address:invalid_phone');
    expect(vm.saved, isNull);
    expect(vm.saving, isFalse);
  });
}
