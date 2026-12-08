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

  /// The provider the map should use: [provider] itself unless a tap is set, so
  /// a build with no tap runs the same code it ran before.
  static VectorTileProvider wrap(VectorTileProvider provider) =>
      tap == null ? provider : _TappedProvider(provider);
}

class _TappedProvider implements VectorTileProvider {
  _TappedProvider(this._inner);

  final VectorTileProvider _inner;

  @override
  Future<Uint8List> provide(TileIdentity tile) {
    MapTileLog.tap?.call(tile.z, tile.x, tile.y);
    return _inner.provide(tile);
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
