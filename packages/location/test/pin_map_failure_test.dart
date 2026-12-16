import 'dart:async';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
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

Future<_Style> _styleNever(String language) => Completer<_Style>().future;

Future<_Style> _styleFails(String language) async =>
    throw StateError('no style');

Future<_Style> _styleOk(String language) async =>
    (theme: await MapTheme.load(language), placeholderRgb: null);

MapArchive _archive() => MapArchive(provider: _NoTiles(), close: () async {});

const _notice = "The map didn't load.";
const _detail = "That's usually a connection problem.";
const _retry = 'Try again';

Widget _screen(PinMap map) => MaterialApp(
      locale: const Locale('en'),
      theme: AppTheme.light(),
      localizationsDelegates: LocationLocalizations.localizationsDelegates,
      supportedLocales: LocationLocalizations.supportedLocales,
      home: map,
    );

PinMap _map({
  required MapArchiveOpen open,
  MapStyleRead? readStyle,
  Duration bound = AppDuration.mapOpenBound,
  ValueChanged<PinMapStatus>? onStatus,
}) =>
    PinMap(
      pin: null,
      centre: const LocationFix(latitude: 31.1316, longitude: 33.7984),
      onPinChanged: (_) {},
      unavailable: const Text('fallback'),
      tilesUrl: 'https://tiles.example/planet.pmtiles',
      openArchive: open,
      readStyle: readStyle ?? _styleNever,
      openBound: bound,
      onStatus: onStatus,
    );

/// Two frames: the first runs the future's own continuation, the second draws
/// what it set. A single pump after a failed future shows the frame before it.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

void main() {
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
    // the notice says why as well as what, in the design system's error state
    expect(find.text(_detail), findsOneWidget);
    expect(find.text(_retry), findsOneWidget);
    expect(attempts, 1);

    await tester.tap(find.text(_retry));
    await _settle(tester);

    expect(attempts, 2, reason: 'the retry re-opens rather than redrawing');
    expect(find.text(_notice), findsOneWidget, reason: 'it failed again');
  });

  testWidgets('an open that never comes back says so when the bound fires', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(
        _map(
          open: (url) => Completer<MapArchive>().future,
          bound: const Duration(milliseconds: 50),
        ),
      ),
    );
    await _settle(tester);
    expect(find.text(_notice), findsNothing);

    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(_notice), findsOneWidget);
  });

  testWidgets('an open that lands after the bound takes the notice away', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(
        _map(
          open: (url) => Future<MapArchive>.delayed(
            const Duration(milliseconds: 400),
            _archive,
          ),
          bound: const Duration(milliseconds: 50),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(_notice), findsOneWidget, reason: 'the bound fired');

    await tester.pump(const Duration(milliseconds: 400));
    await _settle(tester);
    expect(find.text(_notice), findsNothing, reason: 'the map arrived late');
  });

  testWidgets('a style that fails says so, with the archive open', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(
        _map(open: (url) async => _archive(), readStyle: _styleFails),
      ),
    );
    await _settle(tester);

    expect(find.text(_notice), findsOneWidget);
  });

  testWidgets('the caller hears the wait, then the failure', (tester) async {
    final heard = <PinMapStatus>[];
    await tester.pumpWidget(
      _screen(
        _map(
          open: (url) async => throw StateError('no archive'),
          onStatus: heard.add,
        ),
      ),
    );
    await _settle(tester);
    // the picker starts on the wait, so the first report changes nothing on
    // screen; the failure is the one that draws the notice and hides the pin
    expect(heard, [PinMapStatus.loading, PinMapStatus.failed]);
  });

  testWidgets('a map that opens and styles is reported ready', (tester) async {
    final heard = <PinMapStatus>[];
    await tester.pumpWidget(
      _screen(
        _map(
          open: (url) async => _archive(),
          readStyle: _styleOk,
          onStatus: heard.add,
        ),
      ),
    );
    await _settle(tester);
    expect(heard.last, PinMapStatus.ready);
    expect(find.text(_notice), findsNothing);
    // the tile layer schedules a debounce when it mounts; let it run so the
    // test does not end with a timer the layer never got to fire
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 4));
  });
}
