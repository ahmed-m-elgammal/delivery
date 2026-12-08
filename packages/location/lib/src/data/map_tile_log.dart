import 'dart:typed_data';

import 'package:vector_map_tiles/vector_map_tiles.dart';

/// A tap on the tiles the map asks its provider for, off unless something
/// installs one.
///
/// It exists because a request cannot be traced back to a tile from the network
/// side: PMTiles stores identical tiles once and every tile id in a run reads
/// the same byte range, so a range seen six times is either one tile fetched
/// six times or six tiles that happen to be identical. Only the tile id the
/// layer asked for separates those two, and the layer asks here.
abstract final class MapTileLog {
  /// Called for every tile the map requests. Null in production.
  static void Function(int z, int x, int y)? tap;

  /// Called when the picker shows a spinner instead of the map, and when it
  /// replaces that spinner with the map. The bench uses the pair to measure what
  /// a user on a slow link actually sees: the map on screen with nothing drawn
  /// on it yet. Null in production.
  static void Function()? spinner;
  static void Function()? mapShown;

  /// Called when a loading indicator enters the widget tree and when it leaves
  /// it. The pair is the only evidence that the indicator over the map ever
  /// clears: on a warm start the tiles come from the disk cache and the
  /// provider is never called, so nothing else in the log would say whether the
  /// spinner is still sitting on a drawn map. Null in production.
  static void Function()? indicatorShown;
  static void Function()? indicatorGone;

  /// Called when a requested tile's bytes come back, so a run can time the
  /// last tile of the first screen instead of guessing it from the paint. Not
  /// called for a fetch that failed: an error is not an arrival.
  static void Function(int z, int x, int y)? arrived;

  /// The provider the map should use: [provider] itself unless a tap or an
  /// arrival hook is set, so a build with neither runs the same code it ran
  /// before.
  static VectorTileProvider wrap(VectorTileProvider provider) =>
      tap == null && arrived == null ? provider : _TappedProvider(provider);
}

class _TappedProvider implements VectorTileProvider {
  _TappedProvider(this._inner);

  final VectorTileProvider _inner;

  @override
  Future<Uint8List> provide(TileIdentity tile) {
    MapTileLog.tap?.call(tile.z, tile.x, tile.y);
    final arrival = MapTileLog.arrived;
    if (arrival == null) return _inner.provide(tile);
    // then, not whenComplete: a fetch that threw never arrived
    return _inner.provide(tile).then((bytes) {
      arrival(tile.z, tile.x, tile.y);
      return bytes;
    });
  }

  @override
  int get maximumZoom => _inner.maximumZoom;

  @override
  int get minimumZoom => _inner.minimumZoom;

  @override
  TileOffset get tileOffset => _inner.tileOffset;

  @override
  TileProviderType get type => _inner.type;
}
