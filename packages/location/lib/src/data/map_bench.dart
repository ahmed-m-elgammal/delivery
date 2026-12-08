import 'dart:math' as math;
import 'dart:typed_data';

import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_map_tiles_pmtiles/vector_map_tiles_pmtiles.dart';

import '../domain/location_fix.dart';

/// One tile as it came back, so a tile number can be reported on its own.
class TileSample {
  const TileSample({
    required this.zoom,
    required this.x,
    required this.y,
    required this.ms,
    required this.bytes,
    this.error,
    this.repeat = false,
  });

  final int zoom;
  final int x;
  final int y;

  /// Wall time for the whole call: archive lookup, range requests, decode.
  final int ms;
  final int bytes;
  final String? error;

  /// The same tile fetched a second time, right after the first: what a view
  /// change pays again if nothing in the chain kept it.
  final bool repeat;

  Map<String, Object?> toJson() => <String, Object?>{
    'z': zoom,
    'x': x,
    'y': y,
    'ms': ms,
    'bytes': bytes,
    if (repeat) 'repeat': true,
    if (error != null) 'error': error,
  };
}

/// Fetches the tiles the picker's first screen needs and times each one.
///
/// It goes through [PmTilesVectorTileProvider], the same provider the map uses,
/// so the archive lookup, the range requests and the decode are the real ones.
/// It is a measurement aid, not app behaviour: only the check build
/// (app/lib/map_bench_main.dart) calls it, and it changes nothing the map
/// draws. Keeping it here rather than in the check build is what keeps the tile
/// number separate from the frame number: they are measured in different runs,
/// so a warm edge cache from one cannot flatter the other.
Future<({int openMs, List<TileSample> tiles})> benchTiles({
  required String tilesUrl,
  required LocationFix centre,
  List<int> zooms = const <int>[12, 15],
  int radius = 1,
}) async {
  // The archive open (header and root directory) is its own number: the app's
  // gap between the header arriving and the first tile being asked for starts
  // where this ends.
  final open = Stopwatch()..start();
  final provider = await PmTilesVectorTileProvider.fromSource(tilesUrl);
  open.stop();
  final out = <TileSample>[];
  try {
    for (final zoom in zooms) {
      final home = tileAt(centre, zoom);
      for (var dx = -radius; dx <= radius; dx++) {
        for (var dy = -radius; dy <= radius; dy++) {
          final x = home.x + dx;
          final y = home.y + dy;
          final watch = Stopwatch()..start();
          try {
            final Uint8List bytes = await provider.provide(
              TileIdentity(zoom, x, y),
            );
            watch.stop();
            out.add(
              TileSample(
                zoom: zoom,
                x: x,
                y: y,
                ms: watch.elapsedMilliseconds,
                bytes: bytes.length,
              ),
            );
          } on Object catch (error) {
            watch.stop();
            out.add(
              TileSample(
                zoom: zoom,
                x: x,
                y: y,
                ms: watch.elapsedMilliseconds,
                bytes: 0,
                error: error.toString(),
              ),
            );
          }
        }
      }
    }
    // The same tile again, last: if this one costs a round trip, the directory
    // lookups were not kept and every view change pays for them again.
    final first = zooms.first;
    final again = tileAt(centre, first);
    final watch = Stopwatch()..start();
    try {
      final Uint8List bytes = await provider.provide(
        TileIdentity(first, again.x, again.y),
      );
      watch.stop();
      out.add(
        TileSample(
          zoom: first,
          x: again.x,
          y: again.y,
          ms: watch.elapsedMilliseconds,
          bytes: bytes.length,
          repeat: true,
        ),
      );
    } on Object catch (error) {
      watch.stop();
      out.add(
        TileSample(
          zoom: first,
          x: again.x,
          y: again.y,
          ms: watch.elapsedMilliseconds,
          bytes: 0,
          error: error.toString(),
          repeat: true,
        ),
      );
    }
  } finally {
    await provider.archive.close();
  }
  return (openMs: open.elapsedMilliseconds, tiles: out);
}

/// Slippy-map tile coordinates for a point, the scheme the archive is indexed
/// by (Web Mercator).
({int x, int y}) tileAt(LocationFix point, int zoom) {
  final n = 1 << zoom;
  final lat = point.latitude * math.pi / 180;
  final x = ((point.longitude + 180) / 360 * n).floor();
  final y =
      ((1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) / 2 * n)
          .floor();
  return (x: x.clamp(0, n - 1), y: y.clamp(0, n - 1));
}
