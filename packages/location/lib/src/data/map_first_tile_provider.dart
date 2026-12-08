import 'dart:typed_data';

import 'package:vector_map_tiles/vector_map_tiles.dart';

/// A tile provider that reports when the map first asks for a tile, and when
/// the first one comes back.
///
/// The spinner over an undrawn map used to learn this from the map's pixels.
/// This is the same fact from the side that knows it, and it carries one thing
/// pixels cannot say cheaply: a warm start never asks at all, because the
/// package answers from its own cache before the provider is reached, so
/// "nothing was requested" is the signal that there is no fetch to wait for.
class FirstTileProvider implements VectorTileProvider {
  FirstTileProvider(this._inner, {this.onRequest, this.onArrival});

  final VectorTileProvider _inner;

  /// Called before the first request is passed on. Null when nothing listens.
  final void Function()? onRequest;

  /// Called when a request's bytes come back. Not called for a fetch that
  /// failed: an error is not an arrival.
  final void Function()? onArrival;

  bool _requested = false;
  bool _arrived = false;

  @override
  Future<Uint8List> provide(TileIdentity tile) {
    if (!_requested) {
      _requested = true;
      onRequest?.call();
    }
    final arrival = onArrival;
    if (arrival == null || _arrived) return _inner.provide(tile);
    return _inner.provide(tile).then((bytes) {
      if (!_arrived) {
        _arrived = true;
        arrival();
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
