import 'package:flutter/rendering.dart';

import 'vendor_map_pin.dart';

/// One shop's claim on a label: everywhere the name could go, best first, and
/// how much it deserves to be drawn.
///
/// The rectangles are in the map's own pixel space, so two of them overlap
/// exactly when the labels would cross.
class PinLabelClaim {
  const PinLabelClaim({
    required this.id,
    required this.slots,
    required this.open,
    required this.selected,
    required this.order,
  });

  final String id;

  /// Below the dot, then above it, then to its right, then to its left. The
  /// map computes them; the rule below only picks one.
  final List<Rect> slots;

  /// The shop is taking orders now.
  final bool open;

  /// The customer chose this pin.
  final bool selected;

  /// Where the pin came in the list the map was given, which does not change
  /// between rebuilds.
  final int order;
}

/// Which name goes where, as an index into that claim's slots; names that fit
/// nowhere are absent.
///
/// Every pin wants its name, and a name may not cross another name or land on
/// any dot. Where two names would collide the shop taking orders keeps its
/// place while the other moves or loses it; the chosen pin picks first, so the
/// card and the map agree about which shop is open; ties fall back to the order
/// the pins arrived in, so the same shops keep the same names between rebuilds
/// instead of flickering.
///
/// [reserved] is every pin's dot, claimed before any name is placed: a name is
/// a caption for a dot and must never cover one, and a pin whose name loses
/// still has to be visible - the shop a customer needs to see and skip was the
/// one being buried.
///
/// A name that fits nowhere is not gone: the dot stays, and the card on tap
/// carries the name.
Map<String, int> planPinLabels(
  Iterable<PinLabelClaim> claims, {
  Iterable<Rect> reserved = const [],
}) {
  final ranked = [...claims]
    ..sort((a, b) {
      if (a.selected != b.selected) return a.selected ? -1 : 1;
      if (a.open != b.open) return a.open ? -1 : 1;
      return a.order.compareTo(b.order);
    });

  // a hair of padding, so two labels that merely touch still read as separate
  const gap = 2.0;
  final kept = <Rect>[...reserved];
  final plan = <String, int>{};
  for (final claim in ranked) {
    for (var slot = 0; slot < claim.slots.length; slot++) {
      final rect = claim.slots[slot];
      if (kept.any((taken) => taken.overlaps(rect.inflate(gap)))) continue;
      kept.add(rect);
      plan[claim.id] = slot;
      break;
    }
  }
  return plan;
}

/// A pin as it stands on the screen: where its dot is, what its name says, and
/// how much it deserves that name.
class PinOnScreen {
  const PinOnScreen({
    required this.id,
    required this.name,
    required this.at,
    required this.open,
    required this.selected,
  });

  final String id;
  final String name;

  /// The dot's centre, in the map's pixel space.
  final Offset at;
  final bool open;
  final bool selected;
}

/// The claims and the reserved dots for a set of pins, laid out with the pin's
/// own geometry: a name below the dot first, then above it, then right, then
/// left.
///
/// Here rather than in the screen so that the thing the screen plans and the
/// thing a test plans are the same thing.
({List<PinLabelClaim> claims, List<Rect> dots}) pinClaims(
  List<PinOnScreen> pins, {
  required double Function(String name) widthOf,
}) {
  final claims = <PinLabelClaim>[];
  final dots = <Rect>[];
  for (var i = 0; i < pins.length; i++) {
    final pin = pins[i];
    final width = widthOf(pin.name);
    final dot = VendorMapPin.dotCentre;
    dots.add(
      Rect.fromCenter(
        center: pin.at,
        width: VendorMapPin.dot,
        height: VendorMapPin.dot,
      ),
    );
    claims.add(
      PinLabelClaim(
        id: pin.id,
        slots: [
          for (final slot in PinLabelSlot.values)
            () {
              final inBox = VendorMapPin.labelRect(slot, width);
              return Rect.fromLTWH(
                pin.at.dx + inBox.left - dot.dx,
                pin.at.dy + inBox.top - dot.dy,
                inBox.width,
                inBox.height,
              );
            }(),
        ],
        open: pin.open,
        selected: pin.selected,
        order: i,
      ),
    );
  }
  return (claims: claims, dots: dots);
}
