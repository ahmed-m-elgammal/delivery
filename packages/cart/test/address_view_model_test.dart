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

  @override
  Future<LocationFix?> lastKnownFix() async => null;
}

class _Placement implements OrderPlacement {
  final List<Map<String, Object?>> saved = [];
  OrderFailure? failure;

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
  test(
    'a typed address is savable with no fix, and says what that costs',
    () async {
      final vm = AddressViewModel(_Placement(), _Location(null));
      addTearDown(vm.dispose);
      expect(vm.canSave, isFalse, reason: 'nothing typed yet');

      vm.setLine('12 Nile street');
      vm.setPhone('01000000001');
      // 0175: the point is the normal path, not a condition of saving. A
      // customer who refuses the permission still gets an address.
      expect(vm.canSave, isTrue, reason: 'the line and the phone are enough');
      expect(vm.savesWithoutPoint, isTrue);

      await vm.useMyLocation();
      expect(
        vm.canSave,
        isTrue,
        reason: 'the device gave no fix, the form still saves',
      );
      expect(vm.locationMissing, isTrue, reason: 'and the screen says why');
    },
  );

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
      expect(vm.savesWithoutPoint, isFalse, reason: 'a fix is the normal path');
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
    // the address still saves, without a point, which is what 0175 allows
    expect(vm.canSave, isTrue);
    expect(vm.savesWithoutPoint, isTrue);
  });

  test(
    'a save with no fix sends no coordinates, never a point the app made up',
    () async {
      final placement = _Placement();
      final vm = AddressViewModel(placement, _Location(null));
      addTearDown(vm.dispose);
      vm.setLine('12 Nile street');
      vm.setPhone('01000000001');

      await vm.save();

      expect(placement.saved.single['latitude'], isNull);
      expect(placement.saved.single['longitude'], isNull);
      expect(placement.saved.single['line'], '12 Nile street');
      expect(vm.saved?.id, 'a1');
      expect(vm.failureCode, isNull);
    },
  );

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
