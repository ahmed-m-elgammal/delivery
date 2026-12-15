/// What the phone says about this app's location permission, as the rider
/// screens need to draw it.
///
/// [servicesOff] is separate from the permission on purpose: the switch is the
/// phone's, the permission is the app's, and the sentence a rider needs and the
/// screen that fixes it are different for each.
enum LocationPermissionState {
  /// Allowed, now or always.
  granted,

  /// Refused, and the app may ask again.
  denied,

  /// Refused for good: only the phone's own settings can change it.
  deniedForever,

  /// The phone's location service is off, whatever the app was allowed.
  servicesOff,
}

/// The permission behind a seam, so the sheet and the caption can be tested
/// without a device and without a system dialog.
abstract interface class LocationPermissionGate {
  /// The state now. Never asks.
  Future<LocationPermissionState> state();

  /// Asks the system, once, and answers what it said.
  Future<LocationPermissionState> request();

  /// Opens the screen that can change [state]: the app's settings when the
  /// permission was refused for good, the phone's location switch when the
  /// service itself is off.
  Future<void> openSettings(LocationPermissionState state);
}
