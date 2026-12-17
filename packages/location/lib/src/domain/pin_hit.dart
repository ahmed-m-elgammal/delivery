import 'dart:ui';

/// A pin on the map, as the tap needs it: an id and where it draws.
class TappablePin {
  const TappablePin({required this.id, required this.at});

  final String id;

  /// The pin's own point, in the map's pixel space.
  final Offset at;
}

/// Which pin a tap landed on, or null when it landed on the map.
///
/// The nearest pin wins, by distance to the pin's own point, and only within
/// [radius]. Never by paint order: two shops sixty metres apart used to have
/// overlapping 120 x 52 boxes around them, so the shop drawn last took every
/// tap in the overlap and a customer who tapped one shop got another one's
/// card, with that shop's real name, real fee and a working View shop button.
///
/// [radius] is how far from a pin a tap still counts as that pin. The dot is
/// 20 px across; 26 px is a finger's worth of slack without reaching a shop
/// that is visibly somewhere else.
String? pinAtTap({
  required List<TappablePin> pins,
  required Offset tap,
  double radius = 26,
}) {
  String? best;
  var bestDistance = radius;
  for (final pin in pins) {
    final distance = (pin.at - tap).distance;
    // <= so that pins the same distance apart resolve to the first in the
    // list, which is stable, rather than to whichever came last
    if (distance <= bestDistance) {
      bestDistance = distance;
      best = pin.id;
    }
  }
  return best;
}
