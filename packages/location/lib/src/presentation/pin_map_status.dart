/// What the map can put on screen right now.
///
/// It is five states, not a broken flag, because the four that are not [ready]
/// look different to a customer and are drawn differently: a wait says what it
/// is waiting for, a build with no map file says the map is missing, a map that
/// failed says so and offers the one control that can change it, and a point on
/// ground the archive does not hold says that instead of drawing an empty grid.
enum PinMapStatus {
  /// The archive is opening or the style is being read: nothing to draw yet.
  loading,

  /// The map is drawn.
  ready,

  /// This build has no map file at all. Nothing to retry.
  unavailable,

  /// The map file is configured and could not be drawn.
  failed,

  /// The point is on ground this build's archive has no tiles for. There is no
  /// map to draw there, so the screen says so instead of drawing an empty grid
  /// and calling it a map.
  outsideCoverage,
}
