import 'package:catalog/catalog.dart';
import 'package:orders/orders.dart';

/// What Order again did: units put in the cart and units left out because
/// the item is gone, sold out, or its vendor menu could not be read.
class ReorderResult {
  const ReorderResult({required this.added, required this.skipped});

  final int added;
  final int skipped;

  /// Nothing went in, so the shell should not open an empty cart.
  bool get isEmpty => added == 0;
}

/// Order again: re-reads each vendor's live menu and refills the cart with
/// the items from a past order that can still be bought. Prices come from
/// the menu as it is now, never from the old order; the server prices the
/// order again at checkout anyway (the money rule).
class ReorderUseCase {
  const ReorderUseCase({required this.catalog, required this.cart});

  final CatalogRepository catalog;
  final CartRepository cart;

  Future<ReorderResult> call(PastOrderSummary order) async {
    final byVendor = <String, List<ReorderLine>>{};
    for (final line in order.lines) {
      byVendor.putIfAbsent(line.vendorId, () => []).add(line);
    }
    // Read every menu first, so a failed read leaves the cart as it was.
    final menus = <String, VendorPageData?>{};
    for (final vendorId in byVendor.keys) {
      try {
        menus[vendorId] = await catalog.fetchVendor(vendorId);
      } on Object {
        menus[vendorId] = null;
      }
    }
    final buyable = <(Vendor, Product, int)>[];
    var skipped = 0;
    for (final entry in byVendor.entries) {
      final menu = menus[entry.key];
      for (final line in entry.value) {
        final product = menu?.products
            .where((p) => p.id == line.variantId && !p.soldOut)
            .firstOrNull;
        if (menu == null || product == null) {
          skipped += line.quantity;
        } else {
          buyable.add((menu.vendor, product, line.quantity));
        }
      }
    }
    if (buyable.isEmpty) return ReorderResult(added: 0, skipped: skipped);
    cart.clear();
    var added = 0;
    for (final (vendor, product, quantity) in buyable) {
      for (var i = 0; i < quantity; i++) {
        cart.addItem(vendor, product);
      }
      added += quantity;
    }
    return ReorderResult(added: added, skipped: skipped);
  }
}
