import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_map_tiles_pmtiles/vector_map_tiles_pmtiles.dart';

import 'map_first_tile_provider.dart';
import 'map_tile_log.dart';

/// What the map has asked its provider for, and what came back.
///
/// It exists because the picker does not run the load itself: the layer asks
/// for tiles, so the screen can only report on the load through what the
/// provider saw. Three questions are answered here, and each one is read on
/// every build rather than decided once from a timer:
///
/// - how many requests are out ([outstanding]);
/// - whether any bytes have arrived ([arrived]);
/// - whether every request has settled with nothing drawn ([allFailed]).
///
/// The count, not the first outcome: the first screen goes out as eight
/// requests in one frame, so settling on whichever finished first would call a
/// load failed while seven tiles were still coming.
class MapTileFeed {
  MapTileFeed({this.onChanged});

  /// Called whenever the count or the arrival flag moves. Null when nothing
  /// listens.
  final void Function(int outstanding, bool arrived)? onChanged;

  int _outstanding = 0;
  bool _arrived = false;
  bool _userMoved = false;

  PmTilesVectorTileProvider? _for;
  FirstTileProvider? _inner;
  VectorTileProvider? _source;

  /// Requests in flight.
  int get outstanding => _outstanding;

  /// Requests made since the archive was handed over, whether or not they
  /// settled.
  int get requests => _inner?.requests ?? 0;

  /// Whether any tile's bytes have come back. A failed fetch is not an
  /// arrival: nothing was drawn.
  bool get arrived => _arrived;

  /// Whether the user has taken the map over. Once they have, the initial
  /// load's wait and its failure both belong to nobody.
  bool get userMoved => _userMoved;

  /// Every request settled, none of them drew, and the user has not moved the
  /// map: the map is on screen with nothing on it. That is a failure to say
  /// out loud, not a wait to keep showing.
  bool get allFailed =>
      requests > 0 && _outstanding == 0 && !_arrived && !_userMoved;

  /// The user moved the map, from the first gesture on.
  void moved() {
    if (_userMoved) return;
    _userMoved = true;
  }

  /// The provider the layer should be handed for [tiles].
  ///
  /// Built once per archive: a fresh one every build would count from zero
  /// while the requests in flight belong to the old one.
  VectorTileProvider source(PmTilesVectorTileProvider tiles) {
    if (!identical(tiles, _for)) {
      _for = tiles;
      _outstanding = 0;
      _arrived = false;
      final inner = FirstTileProvider(tiles, onChanged: _onChanged);
      _inner = inner;
      _source = MapTileLog.wrap(inner);
    }
    return _source!;
  }

  void _onChanged(int outstanding, bool arrived) {
    _outstanding = outstanding;
    _arrived = arrived;
    onChanged?.call(outstanding, arrived);
  }
}
