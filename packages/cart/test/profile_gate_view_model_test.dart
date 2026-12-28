import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:orders/orders.dart';

class _Location implements LocationService {
  _Location(this.fix);

  final LocationFix? fix;

  @override
  Future<LocationFix?> currentFix() async => fix;

  @override
  Future<LocationFix?> lastKnownFix() async => null;
}

/// A placement that answers the profile the way the backend would, and records
/// what the screen asked for.
class _Placement implements OrderPlacement {
  _Placement({
    this.status = const ProfileStatus(
      name: false,
      phone: false,
      address: false,
      complete: false,
    ),
  });

  ProfileStatus status;
  final List<Map<String, Object?>> profiles = [];
  final List<Map<String, Object?>> addresses = [];
  OrderFailure? failure;
  /// Refuses only the address half, after the profile half landed.
  OrderFailure? addressFailure;

  @override
  Future<ProfileStatus> profileStatus() async => status;

  @override
  Future<ProfileStatus> saveProfile({String? name, String? phone}) async {
    if (failure != null) throw failure!;
    profiles.add({'name': name, 'phone': phone});
    status = ProfileStatus(
      name: status.name || (name != null && name.isNotEmpty),
      phone: status.phone || (phone != null && phone.isNotEmpty),
      address: status.address,
      complete: false,
      nameValue: name ?? status.nameValue,
      phoneValue: phone ?? status.phoneValue,
    );
    return status;
  }

  @override
  Future<CustomerAddress?> defaultAddress() async => null;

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
    if (addressFailure != null) throw addressFailure!;
    if (failure != null) throw failure!;
    addresses.add({'line': line, 'phone': phone, 'label': label});
    status = ProfileStatus(
      name: status.name,
      phone: status.phone,
      address: true,
      complete: status.complete,
    );
    return CustomerAddress(id: 'a1', line: line, phone: phone);
  }

  @override
  Future<String> placeOrder(PlaceOrderRequest request) async => 'order-1';

  @override
  Future<void> cancelOrder(String orderId, {String reason = ''}) async {}
}

void main() {
  test('the gate asks only for what is missing', () async {
    final placement = _Placement(
      status: const ProfileStatus(
        name: true,
        phone: true,
        address: false,
        complete: false,
        nameValue: 'Ali Max',
        phoneValue: '01000000001',
      ),
    );
    final vm = ProfileGateViewModel(placement, _Location(null));
    addTearDown(vm.dispose);

    await vm.load();

    expect(vm.needsName, isFalse);
    expect(vm.needsPhone, isFalse);
    expect(vm.needsAddress, isTrue);
    expect(vm.canSave, isFalse, reason: 'no address line or fix yet');
  });

  test('what the backend already has is prefilled', () async {
    final placement = _Placement(
      status: const ProfileStatus(
        name: true,
        phone: false,
        address: false,
        complete: false,
        nameValue: 'Ali Max',
      ),
    );
    final vm = ProfileGateViewModel(placement, _Location(null));
    addTearDown(vm.dispose);

    await vm.load();

    expect(vm.name, 'Ali Max');
    expect(vm.needsPhone, isTrue);
  });

  test('saving sends only the missing fields', () async {
    final placement = _Placement(
      status: const ProfileStatus(
        name: true,
        phone: false,
        address: true,
        complete: false,
        nameValue: 'Ali Max',
      ),
    );
    final vm = ProfileGateViewModel(
      placement,
      _Location(const LocationFix(latitude: 30.04, longitude: 31.23)),
    );
    addTearDown(vm.dispose);
    await vm.load();

    vm.setPhone('01000000001');
    await vm.save();

    expect(placement.profiles.single, {'name': null, 'phone': '01000000001'});
  });

  test('the address reuses the phone from the profile', () async {
    final placement = _Placement(
      status: const ProfileStatus(
        name: true,
        phone: true,
        address: false,
        complete: false,
        nameValue: 'Ali Max',
        phoneValue: '01000000001',
      ),
    );
    final vm = ProfileGateViewModel(
      placement,
      _Location(const LocationFix(latitude: 30.04, longitude: 31.23)),
      defaultLabel: 'عنواني',
    );
    addTearDown(vm.dispose);
    await vm.load();

    vm.setLine('12 Nile street');
    await vm.useMyLocation();
    await vm.save();

    expect(placement.addresses.single['phone'], '01000000001');
    expect(placement.addresses.single['label'], 'عنواني');
    expect(vm.done, isTrue);
  });

  test(
    'the gate saves the typed address with no fix and says what that means',
    () async {
      final placement = _Placement(
        status: const ProfileStatus(
          name: true,
          phone: true,
          address: false,
          complete: false,
          phoneValue: '01000000001',
        ),
      );
      // the device refuses, or the phone has location off
      final vm = ProfileGateViewModel(placement, _Location(null));
      addTearDown(vm.dispose);
      await vm.load();

      vm.setLine('12 Nile street');
      expect(
        vm.canSave,
        isTrue,
        reason: 'a typed address is enough since 0175',
      );
      expect(vm.savesWithoutPoint, isTrue);
      expect(
        vm.block,
        isNull,
        reason: 'no point is not a reason to hold the button',
      );

      await vm.save();

      expect(placement.addresses.single['line'], '12 Nile street');
      expect(vm.done, isTrue);
    },
  );

  test('nothing missing closes the gate without asking for anything', () async {
    final placement = _Placement(
      status: const ProfileStatus(
        name: true,
        phone: true,
        address: true,
        complete: true,
      ),
    );
    final vm = ProfileGateViewModel(placement, _Location(null));
    addTearDown(vm.dispose);

    await vm.load();

    expect(vm.done, isTrue);
    expect(vm.canSave, isFalse);
  });

  test('a refused save keeps the backend code for the view', () async {
    final placement = _Placement();
    final vm = ProfileGateViewModel(
      placement,
      _Location(const LocationFix(latitude: 30.04, longitude: 31.23)),
    );
    addTearDown(vm.dispose);
    await vm.load();

    vm.setName('Ali');
    vm.setPhone('01000000001');
    vm.setLine('12 Nile street');
    await vm.useMyLocation();
    placement.failure = const OrderFailure('save_profile:invalid_phone');
    await vm.save();

    expect(vm.failureCode, 'save_profile:invalid_phone');
    expect(vm.done, isFalse);
  });

  test('a refused address keeps the half that landed, and says so', () async {
    final placement = _Placement(
      status: const ProfileStatus(
        name: false,
        phone: false,
        address: false,
        complete: false,
      ),
    );
    final vm = ProfileGateViewModel(placement, _Location(null));
    await vm.load();
    vm.setName('Ali');
    vm.setPhone('01000000001');
    vm.setLine('12 Nile St');

    placement.addressFailure = const OrderFailure('add_address:invalid_line');
    await vm.save();

    expect(vm.failureCode, 'add_address:invalid_line');
    // the profile half is stored: the screen keeps showing it and does not ask
    // for it again
    expect(vm.profileSaved, isTrue);
    expect(vm.needsName, isFalse);
    expect(vm.needsPhone, isFalse);
    expect(placement.profiles.single, {
      'name': 'Ali',
      'phone': '01000000001',
    });
    expect(placement.addresses, isEmpty);
    expect(vm.done, isFalse);
  });

  test('a refused profile save is not reported as a half save', () async {
    final placement = _Placement(
      status: const ProfileStatus(
        name: false,
        phone: false,
        address: false,
        complete: false,
      ),
    );
    final vm = ProfileGateViewModel(placement, _Location(null));
    await vm.load();
    vm.setName('Ali');
    vm.setPhone('12');
    vm.setLine('12 Nile St');

    placement.failure = const OrderFailure('save_profile:invalid_phone');
    await vm.save();

    expect(vm.failureCode, 'save_profile:invalid_phone');
    expect(vm.profileSaved, isFalse);
    expect(vm.needsPhone, isTrue);
  });

  test('an Arabic-Indic number is sent as the digits the backend stores', () async {
    final placement = _Placement(
      status: const ProfileStatus(
        name: false,
        phone: false,
        address: true,
        complete: false,
      ),
    );
    final vm = ProfileGateViewModel(placement, _Location(null));
    await vm.load();
    vm.setName('Ali');
    // the digits an Arabic keypad produces: refused by save_profile (0039:145)
    vm.setPhone('٠١٠٠٠٠٠٠٠٠١');
    await vm.save();

    expect(placement.profiles.single['phone'], '01000000001');
    expect(vm.failureCode, isNull);
  });
}
