/// A place on the map, as the device reports it. The app never computes a
/// point itself: the backend turns these coordinates into the stored location
/// (0037), so this stays two plain numbers.
class LocationFix {
  const LocationFix({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;

  /// A real coordinate: not out of range, and not the (0, 0) a device reports
  /// before it has a fix. The server refuses these too; this check lets the
  /// screen say so before a round trip.
  bool get isUsable =>
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180 &&
      !(latitude == 0 && longitude == 0);

  /// Two fixes are the same place when they are the same two numbers: the map
  /// compares the pin it is given with the one it drew, and identity would say
  /// every rebuild moved it.
  @override
  bool operator ==(Object other) =>
      other is LocationFix &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  @override
  String toString() => 'LocationFix($latitude, $longitude)';
}
