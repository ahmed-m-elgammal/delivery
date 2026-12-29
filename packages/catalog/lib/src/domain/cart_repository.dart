import 'package:flutter/foundation.dart';

import 'catalog_repository.dart';
import 'product.dart';
import 'weight_option.dart';
import 'vendor.dart';

/// The separator between a variant id and the option ids in a cart line key.
/// Punctuation only, kept in one named place.
const cartLineSeparator = '|';

/// The identity of one cart line: the variant, plus the choices made for it,
/// sorted so the same choices picked in a different order are the same line.
///
/// A plain line is keyed by its variant id alone, which is what every line was
/// before options existed: an old saved cart and every existing test keep
/// working unchanged.
String cartLineKey(
  String variantId,
  Iterable<String> optionIds, {
  String? weightOptionId,
}) {
  final ids = optionIds.toList()..sort();
  // a weighed line is the item at one amount: 500 g and 1 kg of the same rice
  // are two lines, exactly as two selections of one variant are
  final parts = [
    variantId,
    if (weightOptionId != null) 'w:$weightOptionId',
    ...ids,
  ];
  return parts.length == 1 ? variantId : parts.join(cartLineSeparator);
}

/// One choice the customer made for a line, as the server priced it.
///
/// [pricePiasters] is the add-on the server resolved for this variant, and
/// [unitPricePiasters] on the line is the server's price for the whole line:
/// the app never adds an option to anything (flow 1.4).
@immutable
class ChosenOption {
  const ChosenOption({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.pricePiasters,
  });

  final String id;
  final String nameEn;
  final String nameAr;
  final int pricePiasters;

  String name(String languageCode) => languageCode == 'ar' ? nameAr : nameEn;
}

/// Immutable cart summary the badge and cart bar listen to on their
/// own, so an add-to-cart tap never rebuilds the page body (perf
/// audit finding 1).
class CartSnapshot {
  const CartSnapshot({required this.itemCount, required this.totalPiasters});

  final int itemCount;

  /// Integer piasters, never a float (the repo money rule).
  final int totalPiasters;
}

/// One product row in the cart with its quantity and, when the item is sold
/// with choices, the choices made.
class CartLine {
  const CartLine({
    required this.product,
    required this.quantity,
    this.options = const [],
    this.serverUnitPricePiasters,
    this.weightOption,
  });

  final Product product;
  final int quantity;

  /// The choices made for this line; empty for a plain line.
  final List<ChosenOption> options;

  /// The server's price for one unit of this exact configuration, or null for a
  /// plain line, whose price is the variant's own from the live menu.
  final int? serverUnitPricePiasters;

  /// The amount this line is for, when the item is sold by weight (rules-v1
  /// section 10). Null on a plain line. The line's money is still the server's:
  /// [unitPricePiasters] is what it charged for this amount, and the app never
  /// multiplies grams by a kilo price itself.
  final WeightOption? weightOption;

  /// Integer piasters, never a float (the repo money rule).
  ///
  /// A weighed line's price is only ever the server's figure for the amount it
  /// carries. The product's own price is the kilo price, so it never stands in:
  /// that is how 500 g of rice read 45.00 (reviewer fault A2), and a line with
  /// no amount at all reads 0 until the quote answers - or refuses it.
  int get unitPricePiasters =>
      serverUnitPricePiasters ?? (product.soldByWeight ? 0 : product.pricePiasters);

  /// Integer piasters: the server's unit price times the quantity.
  int get totalPiasters => unitPricePiasters * quantity;

  /// This line's identity; two selections of one item are two lines.
  String get key => cartLineKey(
    product.id,
    [for (final option in options) option.id],
    weightOptionId: weightOption?.id,
  );

  CartLine copyWith({int? quantity}) => CartLine(
    product: product,
    quantity: quantity ?? this.quantity,
    options: options,
    serverUnitPricePiasters: serverUnitPricePiasters,
    weightOption: weightOption,
  );

  /// The same line at the unit price the server charged for it.
  CartLine withServerPrice(int unitPricePiasters) => CartLine(
    product: product,
    quantity: quantity,
    options: options,
    serverUnitPricePiasters: unitPricePiasters,
    weightOption: weightOption,
  );

  /// The same line with the live menu's product, keeping what the customer
  /// chose and the price the server gave for it.
  CartLine withProduct(Product fresh) => CartLine(
    product: fresh,
    quantity: quantity,
    options: options,
    serverUnitPricePiasters: serverUnitPricePiasters,
    weightOption: weightOption,
  );

  /// True when [product] still offers every choice this line made, at a price
  /// the menu still lists: the cart's re-read drops a line whose choices the
  /// vendor removed rather than quietly sending a different item.
  bool choicesStillOffered(Product fresh) {
    if (options.isEmpty) return true;
    final offered = {
      for (final group in fresh.optionGroups)
        for (final option in group.selectable) option.id: option,
    };
    for (final chosen in options) {
      if (!offered.containsKey(chosen.id)) return false;
    }
    return true;
  }
}

/// One line's price as the server charged it (quote_cart's `lines`, 0167), in
/// the shape the cart seam takes. The app never works one out itself.
@immutable
class QuotedLinePrice {
  const QuotedLinePrice({
    required this.variantId,
    required this.unitPricePiasters,
    this.optionIds = const [],
    this.weightOptionId,
  });

  final String variantId;
  final List<String> optionIds;
  final int unitPricePiasters;

  /// The amount the quote priced, for a weighed line; null on a plain one. It
  /// is part of the line's identity, so the price lands on the 500 g line and
  /// not on the kilo one.
  final String? weightOptionId;
}

/// One vendor's slice of the cart (schema-v1: an order has one part
/// per vendor; the cart mirrors that). Single-vendor by default,
/// multi-vendor behind the feature flag (tasks 1.10).
class CartVendorPart {
  const CartVendorPart({required this.vendor, required this.lines});

  final Vendor vendor;
  final List<CartLine> lines;

  /// Sum of line totals in integer piasters.
  int get subtotalPiasters =>
      lines.fold(0, (sum, line) => sum + line.totalPiasters);

  /// Total units across the part's lines.
  int get itemCount => lines.fold(0, (sum, line) => sum + line.quantity);
}

/// What re-reading the live menu found for the cart (tasks 5.24): the lines it
/// had to drop because the item is gone or sold out, and whether a price or a
/// vendor's delivery fee moved. The customer is told, and the server still
/// prices the order at checkout.
class CartRefresh {
  const CartRefresh({
    this.droppedProductIds = const [],
    this.priceChanged = false,
    this.vendorChanged = false,
  });

  /// Products that left the cart because the menu no longer sells them.
  final List<String> droppedProductIds;

  /// A line's unit price is not what the menu says now.
  final bool priceChanged;

  /// A vendor's own details moved (delivery fee, open state, branch).
  final bool vendorChanged;

  /// True when the cart the customer saw is not the cart they have now.
  bool get changed => droppedProductIds.isNotEmpty || priceChanged || vendorChanged;
}

/// Cart state seam (MVVM audit A11): screens only mutate the cart
/// through this interface, so the composition root owns the instance
/// and can seed it, share it between home, vendor and the cart
/// screen, or back it with the real backend later.
abstract interface class CartRepository {
  /// Live cart summary; the badge and cart bar listen narrowly to
  /// this.
  ValueListenable<CartSnapshot> get cart;

  /// Live vendor parts with their lines; the cart screen listens to
  /// this. Same underlying state as [cart] (reviewer condition 4:
  /// badge, cart bar and cart screen can never drift).
  ValueListenable<List<CartVendorPart>> get parts;

  /// Adds [quantity] units of [product] from [vendor]. [options] and
  /// [unitPricePiasters] are the server's answer for that selection; both are
  /// empty/null for a plain item, which keeps the one-tap add on the menu row.
  void addItem(
    Vendor vendor,
    Product product, {
    List<ChosenOption> options = const [],
    int? unitPricePiasters,
    int quantity = 1,
    WeightOption? weightOption,
  });

  /// Sets the quantity of one line by its [CartLine.key]; 0 removes the line,
  /// and a part with no lines left drops out of the cart.
  void setQuantity(String vendorId, String lineKey, int quantity);

  /// Empties the cart after the order is placed (tasks 5.9).
  void clear();

  /// The last write of this cart to the device that failed, or null when the
  /// last one landed. The lines in memory are right either way; this is what
  /// lets the screen say the copy on the phone is out of date instead of
  /// leaving a cart that comes back on the next launch with nothing said.
  ValueListenable<Object?> get storeFailure;

  /// Writes this cart to the device again, without touching the lines. The
  /// retry under a failed write: the cart on screen is what the device should
  /// hold, so re-running the write is the whole repair.
  Future<void> saveNow();

  /// Takes the server's per-line prices from a cart quote: a line shows the
  /// unit price the server charged for exactly its configuration, a line whose
  /// price moved is reported so the customer sees the same notice a menu price
  /// change gives, and a line the quote did not price is dropped because the
  /// server will not sell it as it stands. An empty list changes nothing (a
  /// quote that carries no lines). Display only: the order is priced again at
  /// checkout.
  CartRefresh applyQuotedPrices(List<QuotedLinePrice> lines);

  /// Re-reads each part's live menu and rebuilds the lines from it, so the
  /// prices and the delivery fee the cart shows are the ones the server will
  /// charge: a moved price follows the menu, an item that is gone or sold out
  /// drops out. A vendor that cannot be read keeps what it had, so a flaky
  /// connection never empties a cart.
  Future<CartRefresh> refresh(CatalogRepository catalog);

  /// The delivery time this cart is for (0352) as the device last saved it, or
  /// null for an order for now.
  ///
  /// It is kept beside the lines because it is the same checkout: a cart that
  /// survives a restart with its time dropped turns a scheduled order into an
  /// immediate one, and the customer finds out when the food is cooked for a
  /// time they are not there for.
  DateTime? get savedSlot;

  /// Saves [slot] with the lines; null forgets it.
  Future<void> saveSlot(DateTime? slot);
}
