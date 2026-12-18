import 'dart:async';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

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

/// Arish, and a box around it: what the real archive covers.
const _arish = MapCoverage(
  minLatitude: 30.9,
  minLongitude: 33.5,
  maxLatitude: 31.3,
  maxLongitude: 34.1,
);

/// Cairo: inside Egypt, outside this file.
const _cairo = MapCoverage(
  minLatitude: 29.9,
  minLongitude: 31.1,
  maxLatitude: 30.2,
  maxLongitude: 31.5,
);

MapArchive _archive({MapCoverage? coverage = _arish}) =>
    MapArchive(provider: _NoTiles(), close: () async {}, coverage: coverage);

const _pickup = MapPin(id: 'pickup', latitude: 31.1316, longitude: 33.7984);
const _drop = MapPin(id: 'drop', latitude: 31.0912, longitude: 33.7712);

const _notice = "The map didn't load.";
const _detail = "That's usually a connection problem.";
const _retry = 'Try again';
const _uncovered = "The map doesn't cover these places.";

Widget _screen(PinsMap map) => MaterialApp(
  locale: const Locale('en'),
  theme: AppTheme.light(),
  localizationsDelegates: LocationLocalizations.localizationsDelegates,
  supportedLocales: LocationLocalizations.supportedLocales,
  home: map,
);

PinsMap _map({
  List<MapPin> pins = const [_pickup, _drop],
  String tilesUrl = 'https://tiles.example/arish.pmtiles',
  MapArchiveOpen? open,
  MapStyleRead? readStyle,
  Widget? uncovered = const Text(_uncovered),
}) => PinsMap(
  pins: pins,
  unavailable: const Text('no map in this build'),
  uncovered: uncovered,
  failureMessage: _notice,
  failureDetail: _detail,
  retryLabel: _retry,
  tilesUrl: tilesUrl,
  openArchive: open ?? (url) async => _archive(),
  readStyle: readStyle ?? _styleOk,
);

/// Two frames: the first runs the future's own continuation, the second draws
/// what it set. A single pump after a failed future shows the frame before it.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

/// The drawn map schedules the tile layer's own debounce on mount; let the
/// timers run so the test does not end holding one, and dispose the tree so
/// the archive is closed the way the screen closes it.
Future<void> _finish(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pumpWidget(const SizedBox());
}

void main() {
  testWidgets('a build with no map file draws the caller\'s state', (
    tester,
  ) async {
    await tester.pumpWidget(_screen(_map(tilesUrl: '')));

    expect(find.text('no map in this build'), findsOneWidget);
    expect(find.byType(MapPinsView), findsNothing);
  });

  testWidgets('with no state to draw it shows nothing at all', (tester) async {
    await tester.pumpWidget(
      _screen(const PinsMap(pins: [_pickup, _drop], tilesUrl: '')),
    );

    expect(find.byType(MapPinsView), findsNothing);
    expect(find.text(_notice), findsNothing);
  });

  testWidgets('an open that throws says so, and the retry opens again', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      _screen(
        _map(
          open: (url) async {
            attempts++;
            throw StateError('no archive');
          },
        ),
      ),
    );
    await _settle(tester);

    expect(find.text(_notice), findsOneWidget);
    expect(find.text(_detail), findsOneWidget);
    expect(find.text(_retry), findsOneWidget);
    expect(attempts, 1);

    await tester.tap(find.text(_retry));
    await _settle(tester);

    expect(attempts, 2, reason: 'the retry re-opens rather than redrawing');
  });

  testWidgets('an open that never comes back says so when the bound fires', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(_map(open: (url) => Completer<MapArchive>().future)),
    );
    await _settle(tester);
    expect(find.text(_notice), findsNothing);

    await tester.pump(AppDuration.mapOpenBound + const Duration(seconds: 1));
    expect(find.text(_notice), findsOneWidget);
  });

  testWidgets('pins the file does not cover say so instead of a blank map', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(_map(open: (url) async => _archive(coverage: _cairo))),
    );
    await _settle(tester);

    expect(find.text(_uncovered), findsOneWidget);
    // a blank map at a place the file has no tiles for is the thing this
    // state exists to prevent, so nothing is drawn behind the words
    expect(find.byType(MapPinsView), findsNothing);
    expect(find.text(_notice), findsNothing, reason: 'this is not a failure');
    expect(find.text(_retry), findsNothing, reason: 'retrying cannot help');
  });

  testWidgets('one pin outside the file is enough to say so', (tester) async {
    await tester.pumpWidget(
      _screen(
        _map(
          pins: const [
            _pickup,
            MapPin(id: 'drop', latitude: 30.05, longitude: 31.24),
          ],
        ),
      ),
    );
    await _settle(tester);

    expect(find.text(_uncovered), findsOneWidget);
  });

  testWidgets('an archive whose header carries no bounds still draws', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(_map(open: (url) async => _archive(coverage: null))),
    );
    await _settle(tester);

    expect(find.byType(MapPinsView), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('pins the file covers are drawn, both of them', (tester) async {
    await tester.pumpWidget(_screen(_map()));
    await _settle(tester);

    final view = tester.widget<MapPinsView>(find.byType(MapPinsView));
    expect(view.pins.map((pin) => pin.id), ['pickup', 'drop']);
    // both ends on screen at once: the fitted area holds both points
    final bounds = view.fitBounds!;
    expect(bounds.contains(const LatLng(31.1316, 33.7984)), isTrue);
    expect(bounds.contains(const LatLng(31.0912, 33.7712)), isTrue);
    await _finish(tester);
  });
}
