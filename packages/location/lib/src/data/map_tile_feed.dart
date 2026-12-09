import 'dart:async';

import 'package:core/core.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';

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
  /// Called whenever the count or the arrival flag moves. Null when nothing
  /// listens.
  void Function(int outstanding, bool arrived)? onChanged;

  int _outstanding = 0;
  bool _arrived = false;
  bool _userMoved = false;
  int _attempt = 0;

  VectorTileProvider? _for;
  FirstTileProvider? _inner;
  VectorTileProvider? _source;

  /// Requests in flight.
  int get outstanding => _outstanding;

  /// Whether the last attempt ended with every request settled and nothing
  /// drawn, held for one settle window before it is reported.
  ///
  /// [outstanding] is zero for an instant every time one request settles before
  /// the next goes out, so a notice keyed on that instant would flash over a map
  /// that is loading. The condition has to hold for [AppDuration.medium] first.
  bool get tilesFailed => _tilesFailed;
  bool _tilesFailed = false;
  Timer? _settle;

  /// How many times the map has been started over. The layer keys itself on
  /// this, so a retry asks the package for the first screen again instead of
  /// reusing what it decided the last time.
  int get attempt => _attempt;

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

  /// Start over: the counts go back to zero and the next [source] builds a
  /// new provider wrapper, so a retry is decided on its own requests. The user
  /// having moved the map is not undone by a retry.
  void reset() {
    _settle?.cancel();
    _settle = null;
    _tilesFailed = false;
    _for = null;
    _inner = null;
    _source = null;
    _outstanding = 0;
    _arrived = false;
    _attempt++;
  }

  /// The user moved the map, from the first gesture on.
  void moved() {
    if (_userMoved) return;
    _userMoved = true;
  }

  /// The provider the layer should be handed for [tiles].
  ///
  /// Built once per archive: a fresh one every build would count from zero
  /// while the requests in flight belong to the old one.
  VectorTileProvider source(VectorTileProvider tiles) {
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
    _settleTiles();
    onChanged?.call(outstanding, arrived);
  }

  void _settleTiles() {
    if (!allFailed) {
      _settle?.cancel();
      _settle = null;
      _tilesFailed = false;
      return;
    }
    if (_settle != null || _tilesFailed) return;
    _settle = Timer(AppDuration.medium, () {
      _settle = null;
      if (!allFailed) return;
      _tilesFailed = true;
      onChanged?.call(_outstanding, _arrived);
    });
  }
}
