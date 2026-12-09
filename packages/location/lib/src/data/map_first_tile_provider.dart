import 'dart:typed_data';

import 'package:vector_map_tiles/vector_map_tiles.dart';

/// A tile provider that reports how many of the map's requests are still in
/// flight, and whether any bytes have come back.
///
/// The spinner over an undrawn map used to learn this from the map's pixels.
/// This is the same fact from the side that knows it, and it carries one thing
/// pixels cannot say cheaply: a warm start never asks at all, because the
/// package answers from its own cache before the provider is reached, so
/// "nothing was requested" is the signal that there is no fetch to wait for.
///
/// The count, not the first outcome. The first screen goes out as eight requests
/// in one frame, so settling on whichever finished first would take the spinner
/// down when one of the eight failed while the other seven were still coming,
/// which is the blank grid with nothing saying tiles are arriving, reached
/// through the error path instead of the cache path.
class FirstTileProvider implements VectorTileProvider {
  FirstTileProvider(this._inner, {this.onChanged});

  final VectorTileProvider _inner;

  /// Called whenever the count or the arrival flag moves. Null when nothing
  /// listens.
  final void Function(int outstanding, bool arrived)? onChanged;

  /// Requests the map has made that have not come back yet, failed or not.
  int _outstanding = 0;

  /// Requests the map has made at all, settled or not. The count of requests
  /// rather than of failures, because "every request settled and none drew"
  /// is a different state from "nothing has been asked for yet" and the two
  /// look identical in [outstanding] alone.
  int _requests = 0;

  /// Whether any tile's bytes have come back. A fetch that failed is not an
  /// arrival: nothing was drawn.
  bool _arrived = false;

  int get outstanding => _outstanding;

  int get requests => _requests;

  bool get arrived => _arrived;

  void _notify() {
    final changed = onChanged;
    if (changed == null) return;
    // A listener that throws must not turn a tile fetch into an error, and must
    // not leave the count wrong for every tile after it.
    try {
      changed(_outstanding, _arrived);
    } on Object {
      // the map is the caller's job; the count is already correct
    }
  }

  @override
  Future<Uint8List> provide(TileIdentity tile) {
    _outstanding++;
    _requests++;
    _notify();
    final Future<Uint8List> pending;
    try {
      pending = _inner.provide(tile);
    } on Object catch (error, stack) {
      // A provider that throws before returning a future has still settled this
      // request: counting it as outstanding for the session would hold the
      // spinner until the backstop.
      _outstanding--;
      _notify();
      Error.throwWithStackTrace(error, stack);
    }
    return pending.then(
      (bytes) {
        _outstanding--;
        _arrived = true;
        _notify();
        return bytes;
      },
      onError: (Object error, StackTrace stack) {
        _outstanding--;
        _notify();
        Error.throwWithStackTrace(error, stack);
      },
    );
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
