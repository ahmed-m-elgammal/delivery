import 'dart:async';
import 'dart:typed_data';

import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

/// The picker on ground the map was never cut over.
///
/// The archive is a North Sinai extract, so a customer in Cairo or 10th of
/// Ramadan has no tiles under their point. The picker used to draw an empty
/// grey grid there and behave as if the map were fine. It now says so, and the
/// two ways to finish still work: the device's own point, and the typed address
/// that saves with no point at all (0175).

class _NoTiles implements VectorTileProvider {
  @override
  Future<Uint8List> provide(TileIdentity tile) => Completer<Uint8List>().future;

  @override
  int get maximumZoom => 15;

  @override
  int get minimumZoom => 0;

  @override
  TileOffset get tileOffset => TileOffset.DEFAULT;

  @override
  TileProviderType get type => TileProviderType.vector;
}

typedef _Style = ({vtr.Theme theme, int? placeholderRgb});

Future<_Style> _styleOk(String language) async =>
    (theme: await MapTheme.load(language), placeholderRgb: null);

/// The archive the app opens, with the box its header states: a file cut over
/// North Sinai holds no tiles outside it.
Future<MapArchive> _opens(String url) async => MapArchive(
  provider: _NoTiles(),
  close: () async {},
  coverage: MapCoverage.northSinai,
);

const _arish = LocationFix(latitude: 31.1316, longitude: 33.7984);
const _cairo = LocationFix(latitude: 30.0444, longitude: 31.2357);

const _tiles = 'https://tiles.example/planet.pmtiles';
const _outside = "This area isn't on the map.";

/// A phone whose current fix is outside the map's coverage: the customer is in
/// Cairo, the archive is North Sinai.
class _CairoFix implements LocationService {
  @override
  Future<LocationFix?> currentFix() async => _cairo;

  /// Nothing known on open, so the picker starts on its own empty state and the
  /// point only arrives from the button.
  @override
  Future<LocationFix?> lastKnownFix() async => null;
}

/// The address is pinned in Cairo and the phone is in Arish: there is ground to
/// draw, and a point that is not on it.
class _ArishFix implements LocationService {
  const _ArishFix();

  @override
  Future<LocationFix?> currentFix() async => _arish;

  @override
  Future<LocationFix?> lastKnownFix() async => _arish;
}

class _NoFix implements LocationService {
  const _NoFix();

  @override
  Future<LocationFix?> currentFix() async => null;

  @override
  Future<LocationFix?> lastKnownFix() async => null;
}

void main() {
  setUpAll(loadBrandFonts);

  late LocationFix? popped;
  var poppedAtAll = false;

  Future<void> open(
    WidgetTester tester, {
    LocationService location = const _NoFix(),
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
                    tilesUrl: _tiles,
                    openArchive: _opens,
                    readStyle: _styleOk,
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

  /// The tile layer schedules a debounce when it mounts. Let it run so the test
  /// does not end with a timer the layer never got to fire.
  Future<void> drain(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 4));
  }

  /// Waits for something the picker draws only once it has been told what the
  /// map can do: the map reports after the frame that draws it, and it is only
  /// mounted once the picker knows a centre.
  Future<void> pumpUntil(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 20; i++) {
      if (finder.evaluate().isNotEmpty) return;
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(finder, findsWidgets, reason: 'never appeared');
  }

  testWidgets('a point outside the coverage says so instead of a blank grid', (
    tester,
  ) async {
    await open(tester, initial: _cairo);
    await pumpUntil(tester, find.text(_outside));

    expect(find.text(_outside), findsOneWidget);
    // no pin over ground the map cannot draw: it would read as a point on a map
    expect(find.byIcon(Icons.location_on), findsNothing);
    // and the way out is there, because typing the address is a whole path
    await pumpUntil(tester, find.text('Type the address instead'));
    expect(find.text('Type the address instead'), findsOneWidget);
    await drain(tester);
  });

  testWidgets('a point inside the coverage draws the map as it always did', (
    tester,
  ) async {
    await open(tester, initial: _arish);
    await pumpUntil(tester, find.byIcon(Icons.location_on));

    expect(find.text(_outside), findsNothing);
    expect(find.byIcon(Icons.location_on), findsOneWidget);
    expect(find.text('Type the address instead'), findsNothing);
    await drain(tester);
  });

  testWidgets('a current location outside the coverage is handled the same '
      'way', (tester) async {
    await open(tester, location: _CairoFix());
    // the picker opens on nothing to show, and the button is the way to a point
    expect(find.text("There's no spot on the map for this address yet. Type the address instead."), findsOneWidget);

    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();
    await pumpUntil(tester, find.text(_outside));

    expect(find.text(_outside), findsOneWidget);
    expect(find.byIcon(Icons.location_on), findsNothing);
    await pumpUntil(tester, find.text('Type the address instead'));
    expect(find.text('Type the address instead'), findsOneWidget);
    await drain(tester);
  });

  testWidgets('the way out of a point outside the coverage hands back no point', (
    tester,
  ) async {
    await open(tester, initial: _cairo);
    await pumpUntil(tester, find.text('Type the address instead'));

    await tester.tap(find.text('Type the address instead'));
    await tester.pumpAndSettle();

    expect(poppedAtAll, isTrue);
    expect(popped, isNull, reason: 'the address is typed, not pointed at');
    await drain(tester);
  });

  testWidgets('a current location outside the coverage cannot be confirmed', (
    tester,
  ) async {
    await open(tester, location: _CairoFix());
    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();
    await pumpUntil(tester, find.text('That spot is off the map. Move the pin closer to your street.'));

    final confirm = tester.widget<AppButton>(
      find.byWidgetPredicate(
        (w) => w is AppButton && w.label == 'Use this point',
      ),
    );
    expect(
      confirm.onPressed,
      isNull,
      reason: 'a point the map refused to draw cannot be the point confirmed',
    );
    await drain(tester);
  });

  testWidgets('a pin outside the coverage keeps the map when there is ground '
      'to show', (tester) async {
    // the address is pinned in Cairo, the phone is in Arish
    await open(tester, initial: _cairo, location: _ArishFix());
    await pumpUntil(tester, find.byType(PinMap));
    // let the archive and the style land, so the map is actually drawn: the
    // pin is drawn only over a drawn map, and a test that read the screen
    // before that would pass whatever the pin does
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(find.byType(PinMap), findsOneWidget, reason: 'there is map to show');
    expect(find.text(_outside), findsNothing, reason: 'not a whole-screen notice');
    expect(find.text('That spot is off the map. Move the pin closer to your street.'), findsOneWidget);
    // The map is drawn on the phone's position, not on the customer's point: a
    // pin in the middle of it would say the customer's point is there, and
    // their real point is nowhere on the screen.
    expect(
      find.byIcon(Icons.location_on),
      findsNothing,
      reason: 'no pin where the customer\'s point is not',
    );
    await drain(tester);
  });
}
