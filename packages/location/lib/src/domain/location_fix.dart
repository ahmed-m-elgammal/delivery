/// A place on the map, as the device reports it. The app never computes a
/// point itself: the backend turns these coordinates into the stored location
/// (0037), so this stays two plain numbers.
class LocationFix {
  const LocationFix({required this.latitude, required this.longitude});

  /// A point written as "latitude,longitude", as a run's own configuration
  /// carries it: the map check and the bench builds are told which point to
  /// open on, and neither of them names one itself. Null when the text is not
  /// two numbers or the point could not be real, so a run with nothing to
  /// measure says so instead of measuring a place nobody chose.
  static LocationFix? tryParse(String text) {
    final parts = text.split(',');
    if (parts.length != 2) return null;
    final latitude = double.tryParse(parts[0].trim());
    final longitude = double.tryParse(parts[1].trim());
    if (latitude == null || longitude == null) return null;
    final fix = LocationFix(latitude: latitude, longitude: longitude);
    return fix.isUsable ? fix : null;
  }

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
