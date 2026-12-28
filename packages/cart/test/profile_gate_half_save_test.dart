import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:orders/orders.dart';

/// The gate's second half: what happens when the address is refused after the
/// profile landed, and the phone number the address needs.
///
/// The save is two calls - save_profile (0039), then add_address (0175) - and
/// the second can fail after the first succeeded. These tests pin down what the
/// gate does with that, and with a phone it cannot read from profile_status,
/// which answers four booleans and never the saved values.

class _Location implements LocationService {
  _Location(this.fix);

  final LocationFix? fix;

  @override
  Future<LocationFix?> currentFix() async => fix;

  @override
  Future<LocationFix?> lastKnownFix() async => null;
}

/// A placement that answers the profile the way the backend would, and records
/// what the screen asked for. [addressFailure] refuses only the second call, so
/// a half save can be staged; [failure] refuses both.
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

  test('a complete profile with no address still gets a phone field', () async {
    // profile_status answers four booleans and no values (0039:83-93), so a
    // customer who saved name and phone from the Profile tab arrives here with
    // nothing to send as the address phone. Before this, the address was
    // refused as invalid_phone with no phone field on the screen: no exit.
    final placement = _Placement(
      status: const ProfileStatus(
        name: true,
        phone: true,
        address: false,
        complete: false,
      ),
    );
    final vm = ProfileGateViewModel(placement, _Location(null));
    await vm.load();

    expect(vm.needsPhone, isFalse);
    expect(vm.asksPhone, isTrue);
    expect(vm.canSave, isFalse);
    expect(vm.block, ProfileGateBlock.phone);

    vm.setPhone('01000000001');
    vm.setLine('12 Nile St');
    expect(vm.canSave, isTrue);
    await vm.save();

    expect(vm.failureCode, isNull);
    expect(placement.addresses.single['phone'], '01000000001');
    // the profile was already complete: nothing of it is written again
    expect(placement.profiles, isEmpty);
    expect(vm.done, isTrue);
  });

  test('the address carries the normalised number, not only the profile', () async {
    final placement = _Placement(
      status: const ProfileStatus(
        name: true,
        phone: true,
        address: false,
        complete: false,
      ),
    );
    final vm = ProfileGateViewModel(placement, _Location(null));
    await vm.load();
    vm.setPhone('٠١٠٠٠٠٠٠٠٠١');
    vm.setLine('12 Nile St');
    await vm.save();

    expect(placement.addresses.single['phone'], '01000000001');
  });

  test('an ASCII number is sent exactly as it was typed', () async {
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
    await vm.save();

    expect(placement.profiles.single['phone'], '01000000001');
    expect(placement.addresses.single['phone'], '01000000001');
  });

  test('a retry after a half save does not send the profile twice', () async {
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
    expect(placement.profiles.length, 1);
    expect(placement.addresses, isEmpty);

    placement.addressFailure = null;
    vm.setLine('12 Nile Street');
    await vm.save();

    // the profile half landed the first time and is not written again
    expect(placement.profiles.length, 1);
    expect(placement.addresses.single['line'], '12 Nile Street');
    expect(vm.failureCode, isNull);
    expect(vm.done, isTrue);
  });
}
