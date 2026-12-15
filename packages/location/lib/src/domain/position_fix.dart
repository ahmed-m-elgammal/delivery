import 'location_fix.dart';

/// One position the device reported, with the circle it arrived in and when it
/// was taken.
///
/// [LocationFix] is the place the app draws a pin at; this is the same place
/// plus the two things a rider's position needs and a customer's address does
/// not: how good the fix is, and how old. Both are nullable because a platform
/// that does not say must read as "unknown", never as "good" or "now".
class PositionFix {
  const PositionFix({required this.point, this.accuracyM, this.takenAt});

  final LocationFix point;

  /// Radius of the accuracy circle, in metres, as the platform reported it.
  final double? accuracyM;

  /// When the device took the fix. A cached fix carries the time it was taken,
  /// which is what makes a stale one detectable.
  final DateTime? takenAt;

  bool get isUsable => point.isUsable;

  @override
  String toString() => 'PositionFix($point, ${accuracyM}m, $takenAt)';
}
