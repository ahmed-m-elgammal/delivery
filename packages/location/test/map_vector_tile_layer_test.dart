import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:location/location.dart';
import 'package:location/src/presentation/map_vector_tile_layer.dart';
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

SpriteStyle _sheet() => SpriteStyle(
  atlasProvider: () async => Uint8List.fromList([137, 80, 78, 71]),
  index: vtr.SpriteIndexReader().read({
    'cafe': {'x': 10, 'y': 20, 'width': 38, 'height': 38, 'pixelRatio': 2},
  }),
);

Widget _screen(Widget layer) => MaterialApp(
  home: FlutterMap(
    options: const MapOptions(
      initialCenter: LatLng(31.1316, 33.7984),
      initialZoom: 14,
    ),
    children: [layer],
  ),
);

void main() {
  testWidgets('a sheet that arrives after the first build starts the layer '
      'over, so the tiles reading it are built with it', (tester) async {
    final theme = await MapTheme.load('en');
    final arrival = Completer<SpriteStyle?>();
    await tester.pumpWidget(
      _screen(
        MapVectorTileLayer(
          theme: theme,
          source: _NoTiles(),
          maximumZoom: 15,
          loadSprites: () => arrival.future,
        ),
      ),
    );

    expect(
      tester.widget<VectorTileLayer>(find.byType(VectorTileLayer)).sprites,
      isNull,
      reason: 'the map draws before the sheet is read',
    );
    final before = tester.element(find.byType(VectorTileLayer));

    arrival.complete(_sheet());
    await tester.pump();
    await tester.pump();

    expect(
      tester.widget<VectorTileLayer>(find.byType(VectorTileLayer)).sprites,
      isNotNull,
    );
    expect(
      identical(before, tester.element(find.byType(VectorTileLayer))),
      isFalse,
      reason: 'the package keeps the sheet it captured at creation, so the '
          'layer has to be a new element for the sheet to reach a tile',
    );

    // the composite layer schedules a cache-constraint timer on mount; let
    // it run so the test does not end holding it
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('no sheet keeps the layer as it is, with no icons', (
    tester,
  ) async {
    final theme = await MapTheme.load('en');
    await tester.pumpWidget(
      _screen(
        MapVectorTileLayer(
          theme: theme,
          source: _NoTiles(),
          maximumZoom: 15,
          loadSprites: () async => null,
        ),
      ),
    );
    await tester.pump();

    final layer = tester.widget<VectorTileLayer>(find.byType(VectorTileLayer));
    expect(layer.sprites, isNull);
    expect(tester.takeException(), isNull);

    // the composite layer schedules a cache-constraint timer on mount; let
    // it run so the test does not end holding it
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpWidget(const SizedBox());
  });
}
