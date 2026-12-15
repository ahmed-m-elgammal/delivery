import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:rider/rider.dart';

/// The phone's answers, in order, and what the rider did in the settings.
class _Gate implements LocationPermissionGate {
  _Gate({required this.state_, this.afterRequest, this.afterSettings});

  LocationPermissionState state_;
  final LocationPermissionState? afterRequest;
  final LocationPermissionState? afterSettings;
  int requests = 0;
  final List<LocationPermissionState> opened = [];

  @override
  Future<LocationPermissionState> state() async => state_;

  @override
  Future<LocationPermissionState> request() async {
    requests++;
    if (afterRequest != null) state_ = afterRequest!;
    return state_;
  }

  @override
  Future<void> openSettings(LocationPermissionState state) async {
    opened.add(state);
    if (afterSettings != null) state_ = afterSettings!;
  }
}

void main() {
  test('nothing is known until the phone is asked', () async {
    final vm = RiderLocationConsentViewModel(gate: _Gate(state_: LocationPermissionState.granted));
    expect(vm.state, RiderLocationConsent.unknown);
    expect(vm.sharing, isFalse, reason: 'unknown is not a yes');
    await vm.load();
    expect(vm.state, RiderLocationConsent.granted);
    expect(vm.sharing, isTrue);
    expect(vm.canAsk, isFalse, reason: 'nothing to ask when it is already granted');
  });

  test('a refusal the app may still ask about is a question', () async {
    final vm = RiderLocationConsentViewModel(
      gate: _Gate(state_: LocationPermissionState.denied, afterRequest: LocationPermissionState.granted),
    );
    await vm.load();
    expect(vm.state, RiderLocationConsent.off);
    expect(vm.canAsk, isTrue);
    expect(vm.sharing, isFalse);

    await vm.ask();
    expect(vm.state, RiderLocationConsent.granted, reason: 'the system dialog answered yes');
    expect(vm.sharing, isTrue);
  });

  test('a refusal for good is a sentence, not a question', () async {
    final vm = RiderLocationConsentViewModel(gate: _Gate(state_: LocationPermissionState.deniedForever));
    await vm.load();
    expect(vm.state, RiderLocationConsent.blocked);
    expect(vm.canAsk, isFalse, reason: 'the system dialog will not appear again');
    expect(vm.sharing, isFalse);
  });

  test('a phone with location switched off is its own state', () async {
    final vm = RiderLocationConsentViewModel(gate: _Gate(state_: LocationPermissionState.servicesOff));
    await vm.load();
    expect(vm.state, RiderLocationConsent.servicesOff);
    expect(vm.canAsk, isFalse);
  });

  test('open settings goes to the screen that can change it, then reads it again', () async {
    final gate = _Gate(
      state_: LocationPermissionState.deniedForever,
      afterSettings: LocationPermissionState.granted,
    );
    final vm = RiderLocationConsentViewModel(gate: gate);
    await vm.load();
    await vm.openSettings();
    expect(gate.opened, [LocationPermissionState.deniedForever],
        reason: 'a refusal for good is fixed in the app settings');
    expect(vm.state, RiderLocationConsent.granted,
        reason: 'the rider turned it on and came back');
    expect(vm.sharing, isTrue);
  });

  test('the phone that will not answer is not a permission', () async {
    final vm = RiderLocationConsentViewModel(gate: _ThrowingGate());
    await vm.load();
    expect(vm.state, RiderLocationConsent.off);
    expect(vm.sharing, isFalse);
  });
}

class _ThrowingGate implements LocationPermissionGate {
  @override
  Future<LocationPermissionState> state() => Future.error(Exception('no plugin'));

  @override
  Future<LocationPermissionState> request() => Future.error(Exception('no plugin'));

  @override
  Future<void> openSettings(LocationPermissionState state) => Future.error(Exception('no plugin'));
}
