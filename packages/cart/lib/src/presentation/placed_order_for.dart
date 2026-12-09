import 'package:catalog/catalog.dart';
import 'package:orders/orders.dart';

import 'order_lines.dart';

/// The order the cart hands the repository for one checkout attempt: what the
/// customer is buying, never a price the client computed (0035), plus the key
/// that makes a retry land on the order it already placed (0108).
///
/// It lives here rather than in the view model so the view model keeps to the
/// size AGENTS.md allows and stays about state, not about shapes.
/// What the order the cart hands the repository is delivered to: the address
/// the customer picked at checkout, or null for their default one.
PlacedOrder placedOrderFor({
  required List<CartVendorPart> parts,
  required int itemCount,
  required int totalPiasters,
  required String note,
  required String? promoCode,
  required Fulfilment fulfilment,
  required String idempotencyKey,
  required String? addressId,
}) =>
    PlacedOrder(
      vendorCount: parts.length,
      itemCount: itemCount,
      totalPiasters: totalPiasters,
      addressId: addressId,
      parts: [
        for (final part in parts)
          PlacedOrderPart(
            vendorNameEn: part.vendor.nameEn,
            vendorNameAr: part.vendor.nameAr,
            itemCount: part.itemCount,
            totalPiasters: part.subtotalPiasters,
          ),
      ],
      note: note,
      promoCode: promoCode,
      fulfilment: fulfilment,
      lines: orderLinesFor(parts, note),
      idempotencyKey: idempotencyKey,
    );
