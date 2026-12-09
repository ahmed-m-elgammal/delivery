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

MapArchive _archive() => MapArchive(provider: _NoTiles(), close: () async {});

const _notice = "The map didn't load.";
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
  ValueChanged<bool>? onBroken,
}) =>
    PinMap(
      pin: null,
      onPinChanged: (_) {},
      unavailable: const Text('fallback'),
      tilesUrl: 'https://tiles.example/planet.pmtiles',
      openArchive: open,
      readStyle: readStyle ?? _styleNever,
      openBound: bound,
      onBroken: onBroken,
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

  testWidgets('the caller hears broken once, and hears it fixed', (
    tester,
  ) async {
    final heard = <bool>[];
    var fail = true;
    await tester.pumpWidget(
      _screen(
        _map(
          open: (url) async {
            if (fail) throw StateError('no archive');
            return _archive();
          },
          onBroken: heard.add,
        ),
      ),
    );
    await _settle(tester);
    // The first frame is drawn before the open has failed, so the caller is
    // told "not broken" and then told the truth: the picker's own default is
    // the same false, so the first report changes nothing on screen.
    expect(heard, [false, true]);

    fail = false;
    await tester.tap(find.text(_retry));
    await _settle(tester);

    expect(heard, [false, true, false]);
  });
}
