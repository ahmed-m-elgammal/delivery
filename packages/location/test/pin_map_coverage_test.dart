import 'dart:async';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

/// What the map does when the point it is asked to show is on ground its
/// archive has no tiles for.
///
/// The archive is a regional extract, so a point outside the box it was cut
/// over has no map behind it however good the connection is. Before this, the
/// map reported itself ready and drew an empty grid: the screen said the map
/// was fine and let a customer confirm a point on nothing.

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

Future<_Style> _styleNever(String language) => Completer<_Style>().future;

/// The real archive's shape, with the box its header states handed in: a file
/// cut over North Sinai holds no tiles outside it.
MapArchive _archive({MapCoverage? coverage = MapCoverage.northSinai}) =>
    MapArchive(provider: _NoTiles(), close: () async {}, coverage: coverage);

Future<MapArchive> _opens(String url) async => _archive();

const _arish = LocationFix(latitude: 31.1316, longitude: 33.7984);
const _cairo = LocationFix(latitude: 30.0444, longitude: 31.2357);

const _outside = "This area isn't on the map.";
const _outsideDetail = "That's the map's own limit, not your connection.";

Widget _screen(PinMap map) => MaterialApp(
  locale: const Locale('en'),
  theme: AppTheme.light(),
  localizationsDelegates: LocationLocalizations.localizationsDelegates,
  supportedLocales: LocationLocalizations.supportedLocales,
  home: map,
);

PinMap _map({
  LocationFix? pin,
  LocationFix centre = _arish,
  MapArchiveOpen? open,
  MapStyleRead? readStyle,
  ValueChanged<PinMapStatus>? onStatus,
}) => PinMap(
  pin: pin,
  centre: centre,
  onPinChanged: (_) {},
  unavailable: const Text('fallback'),
  tilesUrl: 'https://tiles.example/planet.pmtiles',
  openArchive: open ?? _opens,
  readStyle: readStyle ?? _styleOk,
  onStatus: onStatus,
);

/// Two frames: the first runs the open's continuation, the second draws what it
/// set.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

/// The tile layer schedules a debounce when it mounts. Let it run so the test
/// does not end with a timer the layer never got to fire.
Future<void> _drain(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pump(const Duration(seconds: 4));
}

void main() {
  testWidgets('a point outside the archive says so instead of an empty grid', (
    tester,
  ) async {
    final heard = <PinMapStatus>[];
    await tester.pumpWidget(_screen(_map(centre: _cairo, onStatus: heard.add)));
    await _settle(tester);

    expect(find.text(_outside), findsOneWidget);
    expect(find.text(_outsideDetail), findsOneWidget);
    // the point of the notice: no map is drawn over ground the archive cannot
    // draw, so there is no empty grid pretending to be one
    expect(find.byType(FlutterMap), findsNothing);
    expect(heard.last, PinMapStatus.outsideCoverage);
    await _drain(tester);
  });

  testWidgets('a point inside the archive draws the map and says nothing', (
    tester,
  ) async {
    final heard = <PinMapStatus>[];
    await tester.pumpWidget(_screen(_map(centre: _arish, onStatus: heard.add)));
    await _settle(tester);

    expect(find.text(_outside), findsNothing);
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(heard.last, PinMapStatus.ready);
    await _drain(tester);
  });

  testWidgets('an archive that states no bounds keeps drawing every point', (
    tester,
  ) async {
    // a header that never wrote its bounds is a file that did not say, not a
    // file that covers nothing: refusing every point would hide a map that
    // works
    final heard = <PinMapStatus>[];
    await tester.pumpWidget(
      _screen(
        _map(
          centre: _cairo,
          open: (url) async => _archive(coverage: null),
          onStatus: heard.add,
        ),
      ),
    );
    await _settle(tester);

    expect(find.text(_outside), findsNothing);
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(heard.last, PinMapStatus.ready);
    await _drain(tester);
  });

  testWidgets('the notice is not drawn while the archive is still opening', (
    tester,
  ) async {
    // a wait is not a verdict: nothing is known about the ground yet
    await tester.pumpWidget(
      _screen(
        _map(
          centre: _cairo,
          open: (url) => Completer<MapArchive>().future,
          readStyle: _styleNever,
        ),
      ),
    );
    await _settle(tester);

    expect(find.text(_outside), findsNothing);
    expect(find.byType(FlutterMap), findsNothing);
  });

  testWidgets('the notice is said in Arabic too', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        theme: AppTheme.light(),
        localizationsDelegates: LocationLocalizations.localizationsDelegates,
        supportedLocales: LocationLocalizations.supportedLocales,
        home: _map(centre: _cairo),
      ),
    );
    await _settle(tester);

    expect(find.text('المنطقة دي مش على الخريطة.'), findsOneWidget);
    expect(
      find.text('ده حدّ الخريطة نفسها، مش مشكلة في الاتصال.'),
      findsOneWidget,
    );
    await _drain(tester);
  });

  testWidgets('a tap on ground the archive does not hold is refused and said', (
    tester,
  ) async {
    final reported = <LocationFix>[];
    var outsideTaps = 0;
    await tester.pumpWidget(
      _screen(
        PinMap(
          pin: null,
          // 0.002 degrees inside the eastern edge of the box
          centre: const LocationFix(latitude: 31.13, longitude: 34.928),
          onPinChanged: reported.add,
          onOutsideTap: () => outsideTaps++,
          unavailable: const Text('fallback'),
          tilesUrl: 'https://tiles.example/planet.pmtiles',
          openArchive: _opens,
          readStyle: _styleOk,
        ),
      ),
    );
    await _settle(tester);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();

    // The map swallows the first synthetic tap of a widget test: the gesture
    // arena has nothing to resolve against until one has been through it. So a
    // tap on ground it holds goes first, and it is not what this test reads.
    await tester.tap(find.byType(FlutterMap));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    reported.clear();

    // 200 px east of the middle is about 0.07 degrees at this zoom: past 34.93
    await tester.tapAt(
      tester.getCenter(find.byType(FlutterMap)) + const Offset(200, 0),
    );
    await tester.pump();

    expect(
      outsideTaps,
      1,
      reason: 'a tap on ground with no tiles is refused and said, never moved '
          'to the nearest edge in silence',
    );
    expect(
      reported.where(
        (p) => !MapCoverage.northSinai.covers(lat: p.latitude, lon: p.longitude),
      ),
      isEmpty,
      reason: 'and no point outside the box is ever reported as chosen',
    );
    await _drain(tester);
  });
}
