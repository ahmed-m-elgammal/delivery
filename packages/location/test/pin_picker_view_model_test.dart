import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';

class _FakeService implements LocationService {
  _FakeService(this.result, {this.throws = false, this.known});
  LocationFix? result;
  final bool throws;

  /// What the phone already knows, without being asked for a fresh fix.
  final LocationFix? known;
  int calls = 0;
  int knownCalls = 0;

  @override
  Future<LocationFix?> currentFix() async {
    calls++;
    if (throws) throw StateError('no signal');
    return result;
  }

  @override
  Future<LocationFix?> lastKnownFix() async {
    knownCalls++;
    return known;
  }
}

const _arish = LocationFix(latitude: 31.1316, longitude: 33.7984);

void main() {
  test('starts with the given pin only when it is usable', () {
    expect(
      PinPickerViewModel(
        locationService: _FakeService(null),
        initial: _arish,
      ).pin,
      _arish,
    );
    const zero = LocationFix(latitude: 0, longitude: 0);
    expect(
      PinPickerViewModel(
        locationService: _FakeService(null),
        initial: zero,
      ).pin,
      isNull,
    );
  });

  test(
    'a tap sets the pin, an unusable point is ignored, clear removes it',
    () {
      final vm = PinPickerViewModel(locationService: _FakeService(null));
      var notified = 0;
      vm.addListener(() => notified++);
      vm.setPin(_arish);
      expect(vm.pin, _arish);
      vm.setPin(const LocationFix(latitude: 0, longitude: 0));
      vm.setPin(const LocationFix(latitude: 95, longitude: 10));
      expect(vm.pin, _arish);
      expect(notified, 1);
      vm.clear();
      expect(vm.pin, isNull);
    },
  );

  test('use my location: success sets the pin', () async {
    final service = _FakeService(_arish);
    final vm = PinPickerViewModel(locationService: service);
    final pending = vm.useMyLocation();
    expect(vm.locating, isTrue);
    await pending;
    expect(vm.locating, isFalse);
    expect(vm.pin, _arish);
    expect(vm.failure, isNull);
  });

  test(
    'use my location: no fix or an error is a failure, not a crash, and keeps the old pin',
    () async {
      final vm = PinPickerViewModel(
        locationService: _FakeService(null),
        initial: _arish,
      );
      await vm.useMyLocation();
      expect(vm.failure, PinPickerFailure.unavailable);
      expect(vm.pin, _arish);
      final broken = PinPickerViewModel(
        locationService: _FakeService(null, throws: true),
      );
      await broken.useMyLocation();
      expect(broken.failure, PinPickerFailure.unavailable);
      vm.setPin(const LocationFix(latitude: 31.2, longitude: 33.8));
      expect(vm.failure, isNull);
    },
  );

  test('a second tap while locating does not ask twice', () async {
    final service = _FakeService(_arish);
    final vm = PinPickerViewModel(locationService: service);
    final first = vm.useMyLocation();
    await vm.useMyLocation();
    await first;
    expect(service.calls, 1);
  });

  test('a fix arriving after dispose does not notify', () async {
    final vm = PinPickerViewModel(locationService: _FakeService(_arish));
    final pending = vm.useMyLocation();
    vm.dispose();
    await pending;
  });

  test('located is true only after use-my-location takes a fix', () async {
    final vm = PinPickerViewModel(
      locationService: _FakeService(_arish),
      initial: _arish,
    );
    // opened on the address's own point: the customer did nothing to answer
    expect(vm.located, isFalse);
    await vm.useMyLocation();
    expect(vm.located, isTrue);
    // a tap on the map is the customer choosing another point themselves
    vm.setPin(_arish);
    expect(vm.located, isFalse);
    await vm.useMyLocation();
    expect(vm.located, isTrue);
    vm.clear();
    expect(vm.located, isFalse);
  });

  test('with no point and no known position there is nothing to open on', () async {
    final vm = PinPickerViewModel(locationService: _FakeService(null));
    expect(vm.centre, isNull);
    await vm.openOnKnownPosition();
    expect(vm.centre, isNull);
    expect(vm.pin, isNull);
  });

  test('the position the phone knows opens the map, and is not a pin', () async {
    final vm = PinPickerViewModel(
      locationService: _FakeService(null, known: _arish),
    );
    await vm.openOnKnownPosition();
    expect(vm.centre, _arish);
    // nothing is chosen: the customer has not confirmed a point
    expect(vm.pin, isNull);
    expect(vm.located, isFalse);
  });

  test('an address point opens the map, so the phone is not asked at all', () async {
    final service = _FakeService(null, known: _arish);
    final vm = PinPickerViewModel(locationService: service, initial: _arish);
    await vm.openOnKnownPosition();
    expect(vm.centre, _arish);
    expect(service.knownCalls, 0);
  });

  test('a known position arriving after dispose does not notify', () async {
    final vm = PinPickerViewModel(
      locationService: _FakeService(null, known: _arish),
    );
    final pending = vm.openOnKnownPosition();
    vm.dispose();
    await pending;
  });

  test('a location that fails is not a found location', () async {
    final vm = PinPickerViewModel(locationService: _FakeService(null));
    await vm.useMyLocation();
    expect(vm.located, isFalse);
    expect(vm.failure, PinPickerFailure.unavailable);
  });
}
