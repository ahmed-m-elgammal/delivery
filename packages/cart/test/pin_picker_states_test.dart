import 'dart:async';

import 'package:cart/cart.dart';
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

/// The point an address already has, written here as a test's own fixture: the
/// app no longer names one, so a test that needs a saved point says so itself.
const _savedPoint = LocationFix(latitude: 31.1316, longitude: 33.7984);

class _FixedLocation implements LocationService {
  const _FixedLocation();

  @override
  Future<LocationFix?> currentFix() async =>
      const LocationFix(latitude: 31.1400, longitude: 33.8100);

  /// A phone that knows where it is opens the map there before anybody taps.
  @override
  Future<LocationFix?> lastKnownFix() async =>
      const LocationFix(latitude: 31.1400, longitude: 33.8100);
}

class _NoFix implements LocationService {
  const _NoFix();

  @override
  Future<LocationFix?> currentFix() async => null;

  @override
  Future<LocationFix?> lastKnownFix() async => null;
}

/// A phone that already knows where it is: the map opens there without the
/// customer being asked anything.
class _KnownPosition implements LocationService {
  const _KnownPosition();

  @override
  Future<LocationFix?> currentFix() async => null;

  @override
  Future<LocationFix?> lastKnownFix() async => _savedPoint;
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

  /// Waits for something the picker draws only once it has been told what the
  /// map can do.
  ///
  /// The map reports its state after the frame that draws it, and it is only
  /// mounted once the picker knows a centre (the address's own point, or the
  /// position the phone knows, which arrives a hop after open). So anything
  /// that comes from the map's state is a frame or two behind the map itself,
  /// and a fixed count of pumps is a bet on how many hops there are. This waits
  /// for the thing, and says so plainly when it never comes.
  Future<void> pumpUntil(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 20; i++) {
      if (finder.evaluate().isNotEmpty) return;
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(finder, findsWidgets, reason: 'never appeared');
  }

  testWidgets('with no map file the screen says so and offers the way out', (
    tester,
  ) async {
    await open(tester);
    expect(find.text("The map isn't opening right now. Type your address instead."), findsOneWidget);
    await pumpUntil(tester, find.text('Type the address instead'));
    expect(find.text('Type the address instead'), findsOneWidget);
    // the wait's own state must not be on screen at the same time
    expect(find.byType(AppLoadingState), findsNothing);
  });

  testWidgets('the way out closes the picker with no point', (tester) async {
    await open(tester);
    await pumpUntil(tester, find.text('Type the address instead'));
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
    // the escape is the point of this test: a map that failed must not take
    // the way to a typed address with it
    await pumpUntil(tester, find.text('Type the address instead'));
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
    await open(tester, initial: _savedPoint);
    expect(find.text('Location found'), findsNothing);
  });

  testWidgets('a location that fails says so instead of nothing', (
    tester,
  ) async {
    await open(
      tester,
      tilesUrl: _tiles,
      openArchive: _throws,
      location: const _NoFix(),
    );
    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        "We can't find where you are. Turn on location for the app and try "
        'again.',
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

  testWidgets('with no point at all the picker says so instead of guessing', (
    tester,
  ) async {
    await open(tester, location: const _NoFix());
    expect(find.text("There's no spot on the map for this address yet. Type the address instead."), findsOneWidget);
    // no map at a place nobody chose, and the two ways to a point still work
    expect(find.byType(PinMap), findsNothing);
    expect(find.text('Use my current location'), findsOneWidget);
    expect(find.text('Type the address instead'), findsOneWidget);
  });

  testWidgets('a position the phone already knows opens the map there', (
    tester,
  ) async {
    await open(tester, location: const _KnownPosition());
    expect(find.text("There's no spot on the map for this address yet. Type the address instead."), findsNothing);
    await pumpUntil(tester, find.byType(PinMap));
    expect(find.byType(PinMap), findsOneWidget);
  });
}
