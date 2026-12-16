import 'dart:io';

import 'package:cart/cart.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// A tap on the picker's map has to place the point, not just look at it.
///
/// The pin is the middle of the map, so the map reports a new point only when
/// its camera moves, and the confirm button is armed only once a point exists.
/// A tap anywhere on the map has to start that chain, and a widget sitting over
/// the map silently breaks it: the tap never reaches the map, nothing moves,
/// and the button stays grey with no error anywhere. That is how the credit
/// swallowed every tap once.
///
/// These need the map to be built, which needs a tile source, so they run when
/// MAP_TILES_URL is set:
///   flutter test test/pin_picker_tap_test.dart \
///     --dart-define=MAP_TILES_URL=https://.../arish.pmtiles
const _tilesUrl = String.fromEnvironment('MAP_TILES_URL');

/// The position this fake phone already knows. The picker opens the map there,
/// which is what a tap needs: no map, nothing to tap.
const _knownPosition = LocationFix(latitude: 31.1316, longitude: 33.7984);

class _NoLocation implements LocationService {
  @override
  Future<LocationFix?> currentFix() async => null;

  @override
  Future<LocationFix?> lastKnownFix() async => _knownPosition;
}

class _Placement implements OrderPlacement {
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
  }) async => CustomerAddress(id: 'a1', line: line, phone: phone);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  // A skip that says nothing is how the credit bug survived a green suite,
  // so if this file skips the log has to say why. Issue #568 would remove the
  // variable altogether with a small fixture archive in the repo.
  if (_tilesUrl.isEmpty) {
    stdout.writeln(
      'SKIP pin_picker_tap_test: MAP_TILES_URL is empty, and the map reads '
      'its archive over HTTP (see issue #568)',
    );
  }

  // the map reads its archive over HTTP, which flutter_test blocks by default,
  // and it caches tiles through path_provider
  setUp(() {
    HttpOverrides.global = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => Directory.systemTemp.path,
        );
  });

  /// Opens the address form and then the picker, which is the way a customer
  /// gets there: the picker is pushed on its own route.
  Future<void> openPicker(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915) * 2.0;
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    // the tile layer keeps a refresh timer; unmount the map and let it run out
    // so the test does not end with a pending timer
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
    final placement = _Placement();
    final vm = AddressViewModel(placement, _NoLocation())
      ..setLine('12 Assiut St')
      ..setPhone('01000000001');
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
        home: AddressScreen(
          placement: placement,
          locationService: _NoLocation(),
          viewModel: vm,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Choose on map'));
    // the map is built once the style and the tile archive are in hand; the
    // credit is one of its own children, so it is the signal that it is there
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)),
      );
      await tester.pump(const Duration(milliseconds: 500));
      if (find.byType(MapCredit).evaluate().isNotEmpty) break;
    }
    expect(
      find.byType(MapCredit),
      findsOneWidget,
      reason: 'the picker map did not build',
    );
  }

  bool confirmArmed(WidgetTester tester) =>
      tester
          .widget<AppButton>(
            find.ancestor(
              of: find.text('Use this point'),
              matching: find.byType(AppButton),
            ),
          )
          .onPressed !=
      null;

  /// flutter_map only decides a tap once its double-tap window has closed.
  Future<void> tapAndWait(WidgetTester tester, Offset at) async {
    await tester.tapAt(at);
    // the tap is decided once the double-tap window closes, and the point then
    // has to reach the view model and rebuild the button
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('a tap off centre moves the point and arms confirm', (
    tester,
  ) async {
    await openPicker(tester);
    expect(
      confirmArmed(tester),
      isFalse,
      reason: 'nothing is chosen before the customer touches the map',
    );
    final map = tester.getRect(find.byType(PinMap));
    await tapAndWait(
      tester,
      Offset(map.left + map.width * 0.3, map.top + map.height * 0.4),
    );
    expect(
      confirmArmed(tester),
      isTrue,
      reason: 'a tap on the map places a point and arms the confirm button',
    );
  }, skip: _tilesUrl.isEmpty);

  testWidgets('a tap at the exact centre arms confirm', (tester) async {
    await openPicker(tester);
    expect(confirmArmed(tester), isFalse);
    await tapAndWait(tester, tester.getRect(find.byType(PinMap)).center);
    expect(
      confirmArmed(tester),
      isTrue,
      reason: 'tapping the pin itself still chooses that point',
    );
  }, skip: _tilesUrl.isEmpty);
}
