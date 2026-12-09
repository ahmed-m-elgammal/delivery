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

  /// Called at named points on the map's own path, so a window that spans
  /// several of them can be split instead of reported as one number.
  ///
  /// The name is the only argument: the listener stamps it with its own clock,
  /// which is the clock MAPSHOWN and the frames are on, so two marks subtract
  /// cleanly. A mark that carried a duration would be on a third clock and
  /// would not line up with either. Null in production.
  static void Function(String what)? mark;

  /// Called when the picker shows a spinner instead of the map, and when it
  /// replaces that spinner with the map. The bench uses the pair to measure what
  /// a user on a slow link actually sees: the map on screen with nothing drawn
  /// on it yet. Null in production.
  static void Function()? spinner;
  static void Function()? mapShown;

  /// Called when a loading indicator enters the widget tree and when it leaves
  /// it, with the tag of the instance: `pre-map` for the picker's own spinner,
  /// `over-map` for the one that sits on a map with nothing drawn yet.
  ///
  /// The tag is not decoration. There are three instances of that widget and
  /// the provider future resolves asynchronously, so every run - a warm one
  /// included - builds the pre-map spinner first and tears it down when the
  /// map appears. Without the tag a warm log always contains an enter and a
  /// gone, and a spinner stuck over a drawn map would read as healthy. With it
  /// the question is whether `over-map` has a gone, and when. Null in
  /// production.
  static void Function(String where)? indicatorShown;
  static void Function(String where)? indicatorGone;

  /// Called once if one of the hooks above throws. Instrumentation must never
  /// be able to take the map down: a throw in the tap hook once stopped every
  /// tile request dead, and three bench runs came back green with a blank map
  /// because nothing said the hook had failed. The bench turns this into a run
  /// failure. Null in production.
  static void Function(String what)? failure;

  /// Called with each reading of how much of the map's band is still the
  /// style's background colour, and what the readback cost, so the threshold
  /// that clears the indicator can be checked against both ends of a run rather
  /// than believed, and the probe's own tax on the frame budget is visible next
  /// to the frames it runs among. Null in production.
  static void Function(double placeholder, double grid, int probeMs)? bandRead;

  /// Whether the draw watch reads the map's pixels at all.
  ///
  /// On in the app. The bench turns it off for the run whose frame numbers are
  /// published: a readback lands inside the frame window it is measuring, so
  /// the frame table comes from a run with the probe off and the probe's own
  /// cost is reported separately. With the probe off the over-map indicator is
  /// not shown either, so the run is not measuring a spinner instead.
  static bool probeEnabled = true;

  /// Called when a requested tile's bytes come back, so a run can time the
  /// last tile of the first screen instead of guessing it from the paint. Not
  /// called for a fetch that failed: an error is not an arrival.
  static void Function(int z, int x, int y)? arrived;

  /// Every camera position change, before the pin's own guard drops the ones
  /// that repeat: whether the map is still moving is a different question from
  /// whether the pin moved, and the trickle in the tile requests needs it
  /// answered. Null in production.
  static void Function(double lat, double lng, double zoom, bool gesture)?
      camera;

  /// The map widget's laid-out size, whenever it changes. A map whose size grows
  /// asks for one more tile each time it grows, which is one candidate for the
  /// one-tile-at-a-time requests. Null in production.
  static void Function(double width, double height)? mapSize;

  /// The provider the map should use: [provider] itself unless a tap or an
  /// arrival hook is set, so a build with neither runs the same code it ran
  /// before.
  static VectorTileProvider wrap(VectorTileProvider provider) =>
      tap == null && arrived == null ? provider : _TappedProvider(provider);
}

class _TappedProvider implements VectorTileProvider {
  _TappedProvider(this._inner);

  final VectorTileProvider _inner;

  /// Set by the first hook that throws, so a hook that throws on every tile
  /// reports itself once instead of once per tile.
  static bool _hookFailed = false;

  static void _run(void Function() hook, String what) {
    try {
      hook();
    } on Object catch (error) {
      if (_hookFailed) return;
      _hookFailed = true;
      MapTileLog.failure?.call('$what: $error');
    }
  }

  @override
  Future<Uint8List> provide(TileIdentity tile) {
    final tap = MapTileLog.tap;
    if (tap != null) _run(() => tap(tile.z, tile.x, tile.y), 'tap');
    final arrival = MapTileLog.arrived;
    if (arrival == null) return _inner.provide(tile);
    // then, not whenComplete: a fetch that threw never arrived
    return _inner.provide(tile).then((bytes) {
      _run(() => arrival(tile.z, tile.x, tile.y), 'arrived');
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
