import 'position_fix.dart';

/// One position from the device, asked for on demand rather than streamed.
///
/// A rider sends a position every interval the server names, so one call per
/// interval is all the work there is. A stream would keep the GPS awake between
/// sends, which is the battery cost this shape avoids: nothing runs while the
/// loop is stopped, and the loop is stopped whenever the app is not in front of
/// the rider.
///
/// Behind a seam so the rider app can be tested without a device and without a
/// permission dialog.
abstract interface class PositionSource {
  /// The device's position now, or null when there is none to give: permission
  /// refused, location services off, or no signal inside the wait. Null is a
  /// normal answer, not an error.
  Future<PositionFix?> position();
}
