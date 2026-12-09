import 'dart:async';

import 'package:cart/cart.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// What the picker does when the map is not there.
///
/// The rule these check is the one the screen exists for: the customer's job is
/// to choose an address, so no map state may be a dead end. The two buttons
/// under the map work whether or not it was ever drawn, and when it cannot be
/// drawn at all there is a third way out, back to the address form.
class _FixedLocation implements LocationService {
  const _FixedLocation();

  @override
  Future<LocationFix?> currentFix() async =>
      const LocationFix(latitude: 31.1400, longitude: 33.8100);
}

class _NoFix implements LocationService {
  const _NoFix();

  @override
  Future<LocationFix?> currentFix() async => null;
}

const _tiles = 'https://tiles.example/planet.pmtiles';

Future<MapArchive> _throws(String url) async => throw StateError('no archive');

Future<MapArchive> _never(String url) => Completer<MapArchive>().future;

void main() {
  late LocationFix? popped;
  var poppedAtAll = false;

  Future<void> open(
    WidgetTester tester, {
    String tilesUrl = '',
    MapArchiveOpen? openArchive,
    LocationService location = const _FixedLocation(),
    LocationFix? initial,
  }) async {
    popped = null;
    poppedAtAll = false;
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
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              poppedAtAll = true;
              popped = await Navigator.of(context).push<LocationFix>(
                MaterialPageRoute<LocationFix>(
                  builder: (_) => PinPickerScreen(
                    locationService: location,
                    initial: initial,
                    tilesUrl: tilesUrl,
                    openArchive: openArchive,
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump();
  }

  testWidgets('with no map file the screen says so and offers the way out', (
    tester,
  ) async {
    await open(tester);
    expect(find.text("The map isn't available."), findsOneWidget);
    expect(find.text('Type the address instead'), findsOneWidget);
    // the wait's own state must not be on screen at the same time
    expect(find.byType(AppLoadingState), findsNothing);
  });

  testWidgets('the way out closes the picker with no point', (tester) async {
    await open(tester);
    await tester.tap(find.text('Type the address instead'));
    await tester.pumpAndSettle();
    expect(poppedAtAll, isTrue);
    expect(popped, isNull);
  });

  testWidgets('a failed map says why, and keeps the task doable', (
    tester,
  ) async {
    await open(tester, tilesUrl: _tiles, openArchive: _throws);
    expect(find.text("The map didn't load."), findsOneWidget);
    expect(find.text("That's usually a connection problem."), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Type the address instead'), findsOneWidget);

    // the point is still obtainable without a map
    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();
    expect(find.text('Location found'), findsOneWidget);
    await tester.tap(find.text('Use this point'));
    await tester.pumpAndSettle();
    expect(popped?.latitude, closeTo(31.14, 1e-6));
  });

  testWidgets('opening on a point does not claim the location was found', (
    tester,
  ) async {
    await open(tester, initial: launchCity);
    expect(find.text('Location found'), findsNothing);
  });

  testWidgets('a location that fails says so instead of nothing', (
    tester,
  ) async {
    await open(tester, tilesUrl: _tiles, openArchive: _throws, location: const _NoFix());
    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        "Couldn't get your location. Check that location is on and allow the "
        'app to use it.',
      ),
      findsOneWidget,
    );
    expect(find.text('Location found'), findsNothing);
  });

  testWidgets('while the map is loading there is no pin and no way out yet', (
    tester,
  ) async {
    await open(tester, tilesUrl: _tiles, openArchive: _never);
    expect(find.byType(AppLoadingState), findsOneWidget);
    expect(find.byIcon(Icons.location_on), findsNothing);
    // a wait is not a failure: the escape appears only when the map will not
    expect(find.text('Type the address instead'), findsNothing);
    expect(find.text('Use my current location'), findsOneWidget);
  });
}
