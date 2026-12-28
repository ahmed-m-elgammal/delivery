import 'dart:async';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';

class _RecordingTiles implements VectorTileProvider {
  final asked = <TileIdentity>[];

  @override
  Future<Uint8List> provide(TileIdentity tile) {
    asked.add(tile);
    return Completer<Uint8List>().future;
  }

  @override
  int get maximumZoom => 15;

  @override
  int get minimumZoom => 0;

  @override
  TileOffset get tileOffset => TileOffset.DEFAULT;

  @override
  TileProviderType get type => TileProviderType.vector;
}

void main() {
  testWidgets('zooming past the archive asks only for z15 tiles', (
    tester,
  ) async {
    final cache = Directory.systemTemp.createTempSync('map-overzoom-');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
    messenger.setMockMethodCallHandler(pathProvider, (_) async => cache.path);
    final provider = _RecordingTiles();
    final feed = MapTileFeed();
    final controller = MapController();
    final theme = await MapTheme.load('en');
    double? openedZoom;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: AppTheme.light(),
        home: Scaffold(
          body: MapPinsView(
            controller: controller,
            theme: theme,
            source: feed.source(provider),
            feed: feed,
            centre: const LocationFix(latitude: 31.1316, longitude: 33.7984),
            zoom: 18,
            pins: const [],
            creditText: 'OpenStreetMap',
            onMapReady: () => openedZoom = controller.camera.zoom,
          ),
        ),
      ),
    );
    for (var i = 0; i < 12 && provider.asked.isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 125)),
      );
      await tester.pump();
    }

    expect(openedZoom, closeTo(18, 0.001));
    expect(provider.asked, isNotEmpty);
    expect(provider.asked.map((tile) => tile.z).toSet(), {15});

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpWidget(const SizedBox());
    messenger.setMockMethodCallHandler(pathProvider, null);
    cache.deleteSync(recursive: true);
    controller.dispose();
  });
}
