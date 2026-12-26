import 'package:catalog/catalog.dart';
import 'package:orders/orders.dart';

import '../domain/checkout_line_view.dart';
import '../domain/checkout_policy.dart';

/// Everything the order summary draws, worked out once from the server's quote
/// (0167) and the backend's settings, so the view model stays about the cart and
/// no widget decides which number to trust.
///
/// Money is integer piasters throughout and every amount here is the server's:
/// the items total, the delivery fee and the total come from one quote_cart
/// call, and the discount is the backend's own number for the applied code. The
/// one subtraction is quote total minus discount, which is what place_order
/// charges.
class CheckoutSummary {
  const CheckoutSummary({
    required this.parts,
    required this.quote,
    required this.discountPiasters,
    required this.policy,
  });

  /// The cart's live parts, for the lines and their quantities.
  final List<CartVendorPart> parts;

  /// The server's answer, or null before one lands.
  final CartQuote? quote;

  /// The backend's discount for the applied code, in integer piasters.
  final int discountPiasters;

  /// What the backend's settings say about checkout.
  final CheckoutPolicy policy;

  /// Units in the order, summed from the server's own lines. The cart's count
  /// stands in only while no quote has answered, which is a count, not money.
  int get itemCount =>
      quote?.lines.fold<int>(0, (sum, line) => sum + line.quantity) ??
      parts.fold(0, (sum, part) => sum + part.itemCount);

  /// The server's items total; null before a quote answers.
  int? get itemsTotalPiasters => quote?.itemsTotalPiasters;

  /// The server's delivery fee; null before a quote answers.
  int? get deliveryPiasters => quote?.deliveryFeePiasters;

  /// The server's total minus the code's discount, or null without a quote.
  int? get totalPiasters {
    final priced = quote;
    if (priced == null) return null;
    return priced.totalPiasters - discountPiasters;
  }

  /// The free-cancel window the backend will honour, in minutes; null when this
  /// build could not read the setting, and the screen then promises nothing.
  int? get cancelWindowMinutes => policy.cancelWindowMinutes;

  /// The free-cancel promise to print, or null when this build must print
  /// none: the scheduled window under a chosen time, the plain one otherwise.
  CancelPromise? cancelPromise({required bool scheduled}) =>
      policy.promise(scheduled: scheduled);

  /// The order's lines, ready to draw: the customer's cart line, the server's
  /// price for it, and the words for it in [lang]. Quote lines come back in
  /// cart order (0167), so the two lists line up index for index.
  List<CheckoutLineView> linesFor(String lang) {
    final priced = quote?.lines ?? const <CartQuoteLine>[];
    final out = <CheckoutLineView>[];
    var index = 0;
    for (final part in parts) {
      for (final line in part.lines) {
        final quoted = index < priced.length ? priced[index] : null;
        final serverName = quoted?.nameFor(lang) ?? '';
        out.add(
          CheckoutLineView(
            vendorId: part.vendor.id,
            lineKey: line.key,
            name: serverName.isEmpty ? line.product.name(lang) : serverName,
            variantLabel: quoted?.variantLabelFor(lang),
            options: [for (final option in line.options) option.name(lang)],
            quantity: line.quantity,
            lineTotalPiasters: quoted?.lineTotalPiasters ?? line.totalPiasters,
          ),
        );
        index++;
      }
    }
    return out;
  }
}
