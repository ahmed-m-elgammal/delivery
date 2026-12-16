import 'package:catalog/catalog.dart';
import 'package:promo/promo.dart';

import 'cart_promo.dart';

/// The cart as the promo engine takes it: one line per vendor part.
List<PromoLine> promoLinesFor(List<CartVendorPart> parts) => [
  for (final part in parts)
    PromoLine(
      vendorId: part.vendor.id,
      lineTotalPiasters: part.subtotalPiasters,
    ),
];

/// Prices the applied code against the fee the server will charge. A code is
/// priced against the delivery fee, so this runs whenever the cart, the fee or
/// the address moves: the cart must show what place_order will charge (0144).
void repriceAppliedPromo(
  CartPromo promo, {
  required List<CartVendorPart> parts,
  required int deliveryFeePiasters,
}) => promo.reprice(
  lines: promoLinesFor(parts),
  deliveryFeePiasters: deliveryFeePiasters,
);
