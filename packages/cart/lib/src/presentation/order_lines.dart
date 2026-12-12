import 'package:catalog/catalog.dart';
import 'package:orders/orders.dart';

/// What the server needs to price the order: the variant id of every line with
/// its quantity, never a price (0035). The order-level special request rides on
/// the first line of each vendor part, because the backend stores notes per item
/// line and there is no order-level note column.
List<OrderLine> orderLinesFor(List<CartVendorPart> parts, String note) {
  final lines = <OrderLine>[];
  for (final part in parts) {
    for (var i = 0; i < part.lines.length; i++) {
      final line = part.lines[i];
      lines.add(
        OrderLine(
          variantId: line.product.id,
          quantity: line.quantity,
          note: i == 0 ? note : '',
          // the choices this line made, so two selections of one variant reach
          // the server as two different lines (flow 1.4)
          optionIds: [for (final option in line.options) option.id],
        ),
      );
    }
  }
  return lines;
}
