/// The box the app's tile archive was cut from.
///
/// The map is one PMTiles file, and a file only holds the ground it was cut
/// over: outside this box there are no tiles at all, so a camera there draws
/// nothing and the screen can only say the map did not load. That is not a
/// failure of the map, it is a question asked of the wrong ground.
///
/// So the box is data the screens check before they point a camera at a shop:
/// a pin outside it cannot be drawn, and saying so is honest where a blank map
/// is not.
///
/// One type, one question. A box can come from a constant (the launch area
/// below) or from an archive that states its own bounds, and both answer
/// [covers]; a second source adds a constructor here, never a second type,
/// because every caller asks the same question and two types would let a screen
/// check one and draw from the other.
///
/// The values are the ones `.github/workflows/map-tiles.yml` cuts by default
/// (32.20,29.90,34.93,31.52 at maxzoom 15, the North Sinai region the app
/// serves), and `tools/check_map_coverage.py` fails a pull request when the two
/// drift apart: a box bigger than the archive draws pins on ground with no
/// tiles, a box smaller than it hides shops that could have been drawn.
class MapCoverage {
  const MapCoverage({
    required this.minLat,
    required this.minLon,
    required this.maxLat,
    required this.maxLon,
  });

  /// The box an archive states in its own header, or null when it states none.
  ///
  /// A header that never wrote its bounds reads back as 0,0 at both corners.
  /// That is a file that did not say, not a file that covers nothing, and the
  /// two have opposite answers: [isEmpty] turns the first into null here, so a
  /// screen draws the map it was given instead of refusing every point.
  static MapCoverage? fromHeader({
    required double minLat,
    required double minLon,
    required double maxLat,
    required double maxLon,
  }) {
    final box = MapCoverage(
      minLat: minLat,
      minLon: minLon,
      maxLat: maxLat,
      maxLon: maxLon,
    );
    return box.isEmpty ? null : box;
  }

  /// North Sinai, the launch area (docs/hosting-free-tiers-v1.1.md).
  static const northSinai = MapCoverage(
    minLat: 29.90,
    minLon: 32.20,
    maxLat: 31.52,
    maxLon: 34.93,
  );

  final double minLat;
  final double minLon;
  final double maxLat;
  final double maxLon;

  /// Whether the box holds no ground at all: unset, or stated the wrong way
  /// round. Such a box covers nothing rather than everything, because covering
  /// everything is the answer that opens a camera on ground with no tiles.
  bool get isEmpty => minLat >= maxLat || minLon >= maxLon;

  /// Whether a point is inside the box. Edges count: a tile that covers the
  /// edge exists.
  bool covers({required double lat, required double lon}) =>
      !isEmpty &&
      lat >= minLat &&
      lat <= maxLat &&
      lon >= minLon &&
      lon <= maxLon;
}
