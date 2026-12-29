import 'package:catalog/catalog.dart';
import 'package:orders/orders.dart';

import 'reorder_limits.dart';

/// What Order again did: units put in the cart, units left out because the
/// item is gone, sold out, or its vendor menu could not be read, and units left
/// out because the cart may not hold that many vendors.
class ReorderResult {
  const ReorderResult({
    required this.added,
    required this.skipped,
    this.skippedVendors = 0,
  });

  final int added;

  /// Units the live menu no longer offers.
  final int skipped;

  /// Units left out because they belong to a vendor beyond the cart's limit
  /// ([ReorderLimits.vendorLimit]). Reported apart from [skipped]: the item is
  /// on the menu, the cart just cannot hold that many shops.
  final int skippedVendors;

  /// Nothing went in, so the shell should not open an empty cart.
  bool get isEmpty => added == 0;
}

/// Order again: re-reads the live menu and refills the cart with the items
/// from a past order that can still be bought. Prices come from the menu as it
/// is now, never from the old order; the server prices the order again at
/// checkout anyway (the money rule).
///
/// Every vendor comes back. The cart holds several vendors (Ali, 9 Dec 2026,
/// Telegram 84373240: "wait the cart must handle multiple vendors"), which
/// 0160 turned on after 0158 turned it off; the one-vendor rule this use case
/// was first written for is history. So each vendor's menu is read and each
/// vendor's lines are added, up to [ReorderLimits.vendorLimit] vendors - the
/// dashboard's `max_vendors_per_cart` when the flag is on, one vendor when it
/// is off, because that is what place_order would accept.
///
/// Two things can keep a line out, and the customer is told which: the item is
/// gone from the menu or sold out ([ReorderResult.skipped]), or its vendor is
/// past the cart's limit ([ReorderResult.skippedVendors]).
/// The chosen options of a past line, matched against the live menu, or null
/// when the menu no longer sells one of them.
List<ChosenOption>? _chosenOptions(Product product, List<String> optionIds) {
  if (optionIds.isEmpty) return const [];
  final offered = <String, ItemOption>{
    for (final group in product.optionGroups)
      for (final option in group.selectable) option.id: option,
  };
  final chosen = <ChosenOption>[];
  for (final id in optionIds) {
    final option = offered[id];
    if (option == null) return null;
    chosen.add(
      ChosenOption(
        id: option.id,
        nameEn: option.nameEn,
        nameAr: option.nameAr,
        pricePiasters: option.pricePiasters,
      ),
    );
  }
  return chosen;
}

class ReorderUseCase {
  const ReorderUseCase({
    required this.catalog,
    required this.cart,
    this.limits = ReorderLimits.oneVendor,
  });

  final CatalogRepository catalog;
  final CartRepository cart;

  /// How many vendors may come back. One vendor unless the caller read the
  /// dashboard settings: the composition root does, so a failed read restores
  /// the safe shape rather than a cart the server would refuse.
  final ReorderLimits limits;

  Future<ReorderResult> call(PastOrderSummary order) async {
    final byVendor = <String, List<ReorderLine>>{};
    for (final line in order.lines) {
      byVendor.putIfAbsent(line.vendorId, () => []).add(line);
    }
    if (byVendor.isEmpty) return const ReorderResult(added: 0, skipped: 0);

    final vendorIds = byVendor.keys.toList();
    final keeping = vendorIds.take(limits.vendorLimit).toSet();
    // Every menu is read before the cart is touched, so a failed read leaves
    // the cart exactly as it was.
    final menus = <String, VendorPageData?>{};
    for (final vendorId in vendorIds) {
      if (!keeping.contains(vendorId)) continue;
      try {
        menus[vendorId] = await catalog.fetchVendor(vendorId);
      } on Object {
        menus[vendorId] = null;
      }
    }

    final buyable =
        <(Vendor, Product, int, List<ChosenOption>, int?, WeightOption?)>[];
    var skipped = 0;
    var skippedVendors = 0;
    for (final entry in byVendor.entries) {
      if (!keeping.contains(entry.key)) {
        for (final line in entry.value) {
          skippedVendors += line.quantity;
        }
        continue;
      }
      final menu = menus[entry.key];
      for (final line in entry.value) {
        final product = menu?.products
            .where((p) => p.id == line.variantId && !p.soldOut)
            .firstOrNull;
        final chosen = product == null
            ? const <ChosenOption>[]
            : _chosenOptions(product, line.optionIds);
        // the amount a weighed line was bought at, matched by grams: the ids
        // are the shop's and can be re-made, the grams are what the customer
        // chose (reviewer's fourth site).
        //
        // ordered_grams is the amount TIMES the quantity (0369 writes
        // w.grams * l.qty), so the match is on the per-unit amount. Matching
        // the total would find a 1 kg amount for a 2 x 500 g line and charge
        // two kilos for one; a total that does not divide evenly has no
        // per-unit amount at all and the line is skipped.
        final perUnitGrams = line.orderedGrams == null || line.quantity <= 0
            ? null
            : (line.orderedGrams! % line.quantity == 0
                  ? line.orderedGrams! ~/ line.quantity
                  : null);
        final amount = product == null || perUnitGrams == null
            ? null
            : product.weightOptions
                  .where((option) => option.grams == perUnitGrams)
                  .firstOrNull;
        // a choice the menu no longer sells is a line that cannot come back:
        // re-adding it without the choice would be a different item. The same
        // for an amount the shop stopped selling - a weighed line is never
        // re-added without one, because the quote would refuse the whole cart
        if (menu == null ||
            product == null ||
            chosen == null ||
            (line.orderedGrams != null && amount == null)) {
          skipped += line.quantity;
        } else {
          buyable.add((
            menu.vendor,
            product,
            line.quantity,
            chosen,
            line.unitPricePiasters,
            amount,
          ));
        }
      }
    }
    if (buyable.isEmpty) {
      return ReorderResult(
        added: 0,
        skipped: skipped,
        skippedVendors: skippedVendors,
      );
    }
    cart.clear();
    var added = 0;
    for (final (vendor, product, quantity, chosen, unitPrice, amount)
        in buyable) {
      // the price is the server's to give: the cart re-reads it when it opens,
      // and what the past line cost keeps a configured or weighed line from
      // coming back at the bare variant's price in the meantime. For a weighed
      // item that price is the kilo price, so the amount is what carries it.
      cart.addItem(
        vendor,
        product,
        options: chosen,
        unitPricePiasters: chosen.isEmpty && amount == null ? null : unitPrice,
        quantity: quantity,
        weightOption: amount,
      );
      added += quantity;
    }
    return ReorderResult(
      added: added,
      skipped: skipped,
      skippedVendors: skippedVendors,
    );
  }
}
