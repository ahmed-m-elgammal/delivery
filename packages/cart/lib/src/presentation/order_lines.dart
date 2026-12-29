import 'package:catalog/catalog.dart';
import 'package:orders/orders.dart';

/// What the server needs to price the order: the variant id of every line with
/// its quantity, never a price (0035).
///
/// The order-level special request is not here: it goes to the order itself
/// (0232 `orders.note`), so a two-vendor order cannot put one sentence on two
/// dishes. A line's own note stays available for the day a line has one.
List<OrderLine> orderLinesFor(List<CartVendorPart> parts) {
  final lines = <OrderLine>[];
  for (final part in parts) {
    for (final line in part.lines) {
      lines.add(
        OrderLine(
          variantId: line.product.id,
          quantity: line.quantity,

          // the choices this line made, so two selections of one variant reach
          // the server as two different lines (flow 1.4)
          optionIds: [for (final option in line.options) option.id],
          // and the amount a weighed line is for, so the server prices the
          // grams the customer picked (0369)
          weightOptionId: line.weightOption?.id,
        ),
      );
    }
  }
  return lines;
}
