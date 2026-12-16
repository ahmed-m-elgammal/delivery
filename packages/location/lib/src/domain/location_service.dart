import 'location_fix.dart';

/// Where the device is, behind a seam so the address screen can be tested
/// without a real device and without a permission dialog.
abstract interface class LocationService {
  /// The device's current fix, or null when there is none to give: permission
  /// refused, location services off, or no signal. Null is a normal answer the
  /// screen explains, not an error to crash on.
  Future<LocationFix?> currentFix();

  /// The last position the phone already knows, or null when it has none or
  /// will not say. It asks the customer nothing: no dialog and no wait for a
  /// fix, which is what makes it usable as the map's opening point before
  /// anybody has tapped.
  Future<LocationFix?> lastKnownFix();
}
