/// One position the device reported, with the circle it arrived in and when it
/// was taken.
///
/// Plain numbers on purpose. The rider module owns this seam and must not know
/// whether a position comes from a map package, a foreground service or a fake
/// in a test, so it cannot lean on a type another feature owns: importing the
/// map module for a coordinate would put a tile reader and a zip library in the
/// rider's dependency graph for two doubles.
class RiderPosition {
  const RiderPosition({
    required this.latitude,
    required this.longitude,
    this.accuracyM,
    this.takenAt,
  });

  final double latitude;
  final double longitude;

  /// Radius of the accuracy circle, in metres, as the platform reported it.
  /// Null is unknown, never good.
  final double? accuracyM;

  /// When the device took the fix. A cached fix carries the time it was taken,
  /// which is what makes a stale one detectable.
  final DateTime? takenAt;

  /// A real coordinate: not out of range, and not the (0, 0) a device reports
  /// before it has a fix. The server refuses these too, so this only saves the
  /// round trip.
  bool get isUsable =>
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180 &&
      !(latitude == 0 && longitude == 0);

  @override
  String toString() => 'RiderPosition($latitude, $longitude, ${accuracyM}m, $takenAt)';
}

/// One position from the device, asked for on demand rather than streamed.
///
/// A rider sends a position every interval the server names, so one call per
/// interval is all the work there is. A stream would keep the GPS awake between
/// sends, which is the battery cost this shape avoids: nothing runs while the
/// loop is stopped, and the loop is stopped whenever the app is not in front of
/// the rider.
///
/// The implementation lives where the device is (the app's rider wiring, over
/// geolocator), so this module can be tested with a fake and no plugin.
abstract interface class RiderPositionSource {
  /// The device's position now, or null when there is none to give: permission
  /// refused, location services off, or no signal inside the wait. Null is a
  /// normal answer, not an error.
  Future<RiderPosition?> position();
}
