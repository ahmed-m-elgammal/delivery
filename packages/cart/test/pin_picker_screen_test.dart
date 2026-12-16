import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The point an address already has, written here as a test's own fixture: the
/// app no longer names one, so a test that needs a saved point says so itself.
const _savedPoint = LocationFix(latitude: 31.1316, longitude: 33.7984);

/// A device that answers with a fix a street away from that saved point.
class _FixedLocation implements LocationService {
  @override
  Future<LocationFix?> currentFix() async =>
      const LocationFix(latitude: 31.1400, longitude: 33.8100);

  /// A phone that knows where it is opens the map there before anybody taps.
  @override
  Future<LocationFix?> lastKnownFix() async =>
      const LocationFix(latitude: 31.1400, longitude: 33.8100);
}

/// The picker is its own full-screen route: it opens on the point the address
/// already has, "use my location" moves that point, and the confirm button
/// hands the point under the pin back to the address form.
void main() {
  late LocationFix? popped;

  Future<void> open(WidgetTester tester, PinPickerViewModel vm) async {
    popped = null;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CartLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CartLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              popped = await Navigator.of(context).push<LocationFix>(
                MaterialPageRoute<LocationFix>(
                  builder: (_) => PinPickerScreen(
                    locationService: _FixedLocation(),
                    viewModel: vm,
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
  }

  testWidgets('it opens on the address\'s own point and hands it back', (
    tester,
  ) async {
    final vm = PinPickerViewModel(
      locationService: _FixedLocation(),
      initial: _savedPoint,
    );
    addTearDown(vm.dispose);
    await open(tester, vm);
    expect(find.text('Choose your address'), findsOneWidget);
    expect(vm.pin, _savedPoint);
    await tester.tap(find.text('Use this point'));
    await tester.pumpAndSettle();
    expect(popped, _savedPoint);
  });

  testWidgets('use my location moves the pin', (tester) async {
    final vm = PinPickerViewModel(
      locationService: _FixedLocation(),
      initial: _savedPoint,
    );
    addTearDown(vm.dispose);
    await open(tester, vm);
    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();
    expect(vm.pin?.latitude, closeTo(31.14, 1e-6));
    expect(vm.pin?.longitude, closeTo(33.81, 1e-6));
  });

  testWidgets('with no point yet, confirm cannot save the map centre', (
    tester,
  ) async {
    final vm = PinPickerViewModel(locationService: _FixedLocation());
    addTearDown(vm.dispose);
    await open(tester, vm);
    // the map opens on the position the phone knows, but the customer has
    // chosen nothing, so the pin does not exist and confirm must not hand a
    // point back
    expect(vm.pin, isNull);
    await tester.tap(find.text('Use this point'));
    await tester.pumpAndSettle();
    expect(popped, isNull);
  });
}
