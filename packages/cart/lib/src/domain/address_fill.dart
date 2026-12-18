import 'package:location/location.dart';
import 'package:orders/orders.dart';

/// How far a pin may sit from a saved address and still be the same door.
///
/// Forty metres is about one building and its yard: a phone in a town of
/// low-rise blocks lands inside that at the same door, and the neighbour across
/// the street is further away. It is a matching tolerance and not a business
/// value - nothing here moves money - so it is a constant here rather than a
/// dashboard setting; if it ever needs tuning, this is the one place.
const double savedAddressRadiusM = 40;

/// The saved address this point lands on, or null when it lands on none.
///
/// The nearest one inside [radiusM], so a customer with two addresses in one
/// building gets the closer of the two rather than whichever was saved first.
/// An address with no point (0175) is never a match: null is "no point", and
/// treating it as zero would match the Gulf of Guinea.
CustomerAddress? savedAddressAt(
  List<CustomerAddress> saved,
  LocationFix point, {
  double radiusM = savedAddressRadiusM,
}) {
  CustomerAddress? nearest;
  var nearestM = radiusM;
  for (final address in saved) {
    if (!address.hasPoint) continue;
    final metres =
        haversineKm(
          point,
          LocationFix(
            latitude: address.latitude!,
            longitude: address.longitude!,
          ),
        ) *
        1000;
    if (metres > nearestM) continue;
    nearest = address;
    nearestM = metres;
  }
  return nearest;
}

/// The cell a correction is remembered on: about a hundred metres.
///
/// Three decimals of a degree is roughly 110 m of latitude and 95 m of
/// longitude here, deliberately coarser than the forty-metre match above: a
/// customer who fixes a line is telling us about a building, and the next tap
/// in the same doorway has to find it even when the phone lands a few metres
/// off.
String addressCell(LocationFix point) =>
    '${point.latitude.toStringAsFixed(3)},${point.longitude.toStringAsFixed(3)}';

/// What a point could fill, and whether the town was all it named.
///
/// Three states, because the form shows three different things: a line to fill,
/// "only the city was found here" under the field, or nothing at all (which
/// looks exactly like the form before this feature existed).
class AddressFill {
  const AddressFill({this.line, this.cityOnly = false});

  /// The street line to put in the field, or null when there is none.
  final String? line;

  /// True when a street was asked for and only the town came back.
  final bool cityOnly;
}
