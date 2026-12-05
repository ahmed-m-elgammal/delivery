import 'package:flutter_test/flutter_test.dart';
import 'package:vector_map_tiles/src/tile_identity.dart';
import 'package:vector_map_tiles_pmtiles/vector_map_tiles_pmtiles.dart';

// The map reader (pmtiles) asks for archive 3 and the app's lottie asks for 4,
// so app/pubspec.yaml overrides to 4. This reads a real tile through that
// combination: if a future update breaks the gzip step, this fails.
void main() {
  test('a real Protomaps tile around Arish is read and decompressed', () async {
    final provider = await PmTilesVectorTileProvider.fromSource(
      'test/fixtures/arish_tiny.pmtiles',
    );
    // zoom 12 tile holding 31.1316 N, 33.7984 E
    final tile = await provider.provide(TileIdentity(12, 2432, 1674));
    expect(tile.length, greaterThan(1000));
    expect(provider.maximumZoom, 14);
  });
}
