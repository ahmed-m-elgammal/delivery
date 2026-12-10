import 'dart:math' as math;

/// A stop's pin as the server sends it: decimal degrees, WGS84, the shape the
/// admin board already reads for an order's dropped pin (0098). Only
/// rider_card_json sends one, and only for a part the rider holds (0154).
class RiderPin {
  const RiderPin({required this.lat, required this.lon});

  /// Null for anything that is not a complete pair of numbers: no pin, a
  /// payload from a server before 0154, an object with a missing side. It is
  /// never read as a pin at 0,0, which is a real place in the Gulf of Guinea.
  static RiderPin? fromJson(Object? json) {
    if (json is! Map) return null;
    final lat = json['lat'];
    final lon = json['lon'];
    if (lat is! num || lon is! num) return null;
    return RiderPin(lat: lat.toDouble(), lon: lon.toDouble());
  }

  final double lat;
  final double lon;
}

/// Where a stop opens in the device's maps app, or null when the card carries
/// nothing to route to.
///
/// A pin is a directions link to the exact point. With no pin the text address
/// is searched instead, so a rider still gets one tap into a maps app and the
/// button never opens nothing. Same link shape the admin dashboard uses for a
/// dropped pin (web/src/features/admin-orders/domain/order-actions.ts).
Uri? riderStopLink({RiderPin? pin, String? address}) {
  final pinHere = pin;
  if (pinHere != null) {
    // The same link the dashboard builds, comma and all: Uri's query encoding
    // would send the pair as 30.040000%2C31.250000, which maps accepts but no
    // longer reads like the link it is.
    return Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination='
      '${_degrees(pinHere.lat)},${_degrees(pinHere.lon)}',
    );
  }
  final text = address?.trim();
  if (text == null || text.isEmpty) return null;
  // An address is free text in either script, so it is the part that has to be
  // encoded.
  return Uri.parse(
    'https://www.google.com/maps/search/?api=1&query='
    '${Uri.encodeQueryComponent(text)}',
  );
}

/// Six decimals is about 11 cm, past anything a phone can drop, and it never
/// gives the exponent form a plain toString does for a small number.
String _degrees(double value) => value.toStringAsFixed(6);

/// The straight-line distance between two pins, in whole metres, or null when
/// either stop has no pin.
///
/// Straight line, not a road: the app has no routing service, so this is the
/// one distance the card can stand behind (0154 sends both pins). It answers
/// "how far apart are the two stops", never "how far is the drive from here".
int? riderStopsDistanceM(RiderPin? from, RiderPin? to) {
  if (from == null || to == null) return null;
  const earthRadiusM = 6371000.0;
  final dLat = _radians(to.lat - from.lat);
  final dLon = _radians(to.lon - from.lon);
  final lat1 = _radians(from.lat);
  final lat2 = _radians(to.lat);
  // Haversine: stable for the short distances a delivery covers, where the
  // cosine formula loses precision.
  final a =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(lat1) * math.cos(lat2) * math.pow(math.sin(dLon / 2), 2);
  return (2 * earthRadiusM * math.asin(math.sqrt(a))).round();
}

double _radians(double degrees) => degrees * math.pi / 180;
