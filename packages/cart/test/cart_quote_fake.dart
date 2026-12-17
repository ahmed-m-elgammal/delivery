import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:flutter/foundation.dart';
import 'package:orders/orders.dart';

/// A quote source for the tests: it prices a cart the way `quote_cart` does,
/// each line at the cart's own unit price plus the vendor's delivery fee, so a
/// screen that only draws the server's numbers still has numbers to draw.
///
/// It is deliberately not a calculator of its own: it reads the prices the cart
/// already holds, which is what the backend sends back after a menu read.
class FixtureQuoteSource implements CartQuoteSource {
  FixtureQuoteSource(this.repository);

  final CartRepository repository;

  @override
  Future<CartQuote> quoteCart({
    required List<OrderLine> lines,
    required Fulfilment fulfilment,
    String? addressId,
  }) async {
    final parts = repository.parts.value;
    final byVariant = <String, CartLine>{
      for (final part in parts)
        for (final line in part.lines) line.product.id: line,
    };
    final quoted = <CartQuoteLine>[];
    for (final line in lines) {
      final cartLine = byVariant[line.variantId];
      final unit = cartLine?.unitPricePiasters ?? 0;
      quoted.add(
        CartQuoteLine(
          variantId: line.variantId,
          unitPricePiasters: unit,
          lineTotalPiasters: unit * line.quantity,
          quantity: line.quantity,
          optionIds: line.optionIds,
          nameEn: cartLine?.product.nameEn,
          nameAr: cartLine?.product.nameAr,
        ),
      );
    }
    final items = quoted.fold<int>(
      0,
      (sum, line) => sum + line.lineTotalPiasters,
    );
    final fee = fulfilment == Fulfilment.pickup
        ? 0
        : parts.fold<int>(
            0,
            (sum, part) => sum + part.vendor.deliveryFeePiasters,
          );
    // synchronous, so a test that builds a view model sees the price at once
    // instead of waiting a frame it does not care about
    return SynchronousFuture(CartQuote(
      itemsTotalPiasters: items,
      deliveryFeePiasters: fee,
      totalPiasters: items + fee,
      mode: 'flat',
      lines: quoted,
    ));
  }
}
