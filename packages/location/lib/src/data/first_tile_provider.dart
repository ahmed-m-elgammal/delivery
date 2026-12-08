import 'dart:typed_data';

import 'package:vector_map_tiles/vector_map_tiles.dart';

/// The provider itself, plus one notification when the first tile's bytes come
/// back.
///
/// The picker's spinner goes as soon as the archive and the style are ready, and
/// on a slow link the grid is still empty at that moment: the pin, the credit
/// and the grid's own lines are all that is on screen, with nothing saying tiles
/// are still coming. This is what tells the picker to keep a loading indicator
/// up until the map has actually drawn something, and it fires once.
class FirstTileProvider implements VectorTileProvider {
  FirstTileProvider(this._inner, this._onFirstTile);

  final VectorTileProvider _inner;
  final void Function() _onFirstTile;
  bool _fired = false;

  @override
  Future<Uint8List> provide(TileIdentity tile) {
    final future = _inner.provide(tile);
    if (_fired) return future;
    // then, not whenComplete: a fetch that threw drew nothing
    return future.then((bytes) {
      if (!_fired) {
        _fired = true;
        _onFirstTile();
      }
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
