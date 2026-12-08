import 'dart:math' as math;

import 'location_fix.dart';

const double _earthRadiusKm = 6371.0088;
const double _degreesToRadians = math.pi / 180;

/// Straight-line (great-circle) distance in kilometres. Road distance and the
/// road factor stay on the server's fee engine (0013); this is for sorting and
/// for showing "how far" before an order.
double haversineKm(LocationFix a, LocationFix b) {
  final dLat = (b.latitude - a.latitude) * _degreesToRadians;
  final dLon = (b.longitude - a.longitude) * _degreesToRadians;
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(a.latitude * _degreesToRadians) *
          math.cos(b.latitude * _degreesToRadians) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 * _earthRadiusKm * math.asin(math.min(1, math.sqrt(h)));
}
