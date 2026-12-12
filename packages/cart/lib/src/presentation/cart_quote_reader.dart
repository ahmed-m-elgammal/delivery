import 'package:catalog/catalog.dart';
import 'package:flutter/foundation.dart';
import 'package:orders/orders.dart';

/// The cart's read of the fee the server will charge (0079), kept out of the
/// view model so the view model stays about the order.
///
/// The card's `from_fee` is `base_delivery_fee`, which is only the whole fee in
/// flat mode. While a quote is in hand the cart shows the server's number; with
/// none (no backend, offline) it falls back to the card's, and Place order waits
/// while a read is in flight so the customer never accepts a fee the server has
/// already moved.
class CartQuoteReader {
  CartQuoteReader({
    required this.source,
    required this.onChanged,
    this.cart,
    this.onPricesMoved,
  });

  /// Who prices the fee; null on a build without a backend.
  final CartQuoteSource? source;

  /// Told when the flags move, so the screen redraws.
  final VoidCallback onChanged;

  /// The cart the quote's per-line prices are written to; null leaves the cart
  /// alone and only the fee is read.
  final CartRepository? cart;

  /// Told when a line's price moved or a line was dropped, so the cart says so
  /// the way it already does for a menu price change.
  final void Function(CartRefresh refresh)? onPricesMoved;

  bool _reading = false;
  CartQuote? _quote;
  int _token = 0;

  /// True while the fee is being priced; Place order waits for it.
  bool get reading => _reading;

  /// The fee the server will charge, or null when there is no quote yet.
  int? get feePiasters => _quote?.deliveryFeePiasters;

  /// The server's total for the cart, or null when there is no quote yet.
  int? get totalPiasters => _quote?.totalPiasters;

  /// True when the address is outside the delivery range.
  bool get outOfRange => _quote?.outOfRange ?? false;

  /// Prices the cart as it stands, for the address the order will go to. A
  /// newer read wins, so a slow answer for an older cart never lands on a
  /// newer one.
  Future<void> read(
    List<CartVendorPart> parts,
    Fulfilment fulfilment, {
    String? addressId,
  }) async {
    final who = source;
    if (who == null) return;
    if (parts.isEmpty) {
      if (_quote == null) return;
      _token++;
      _quote = null;
      onChanged();
      return;
    }
    final token = ++_token;
    _reading = true;
    onChanged();
    try {
      final quote = await who.quoteCart(
        lines: [
          for (final part in parts)
            for (final line in part.lines)
              OrderLine(
                variantId: line.product.id,
                quantity: line.quantity,
                optionIds: [for (final option in line.options) option.id],
              ),
        ],
        fulfilment: fulfilment,
        addressId: addressId,
      );
      if (token != _token) return;
      _quote = quote;
      // the server's price for each line, for exactly the choices it was asked
      // about: a line whose add-on moved shows the new number, and a line the
      // quote refused leaves the cart
      final seam = cart;
      if (seam != null) {
        final applied = seam.applyQuotedPrices([
          for (final line in quote.lines)
            QuotedLinePrice(
              variantId: line.variantId,
              optionIds: line.optionIds,
              unitPricePiasters: line.unitPricePiasters,
            ),
        ]);
        if (applied.changed) onPricesMoved?.call(applied);
      }
    } on Object {
      // offline, or the cart is not quotable right now: the card fee stands
      if (token != _token) return;
      _quote = null;
    }
    _reading = false;
    onChanged();
  }
}
