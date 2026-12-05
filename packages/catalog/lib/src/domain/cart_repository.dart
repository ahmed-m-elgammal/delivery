import 'package:flutter/foundation.dart';

import 'catalog_repository.dart';
import 'product.dart';
import 'vendor.dart';

/// Immutable cart summary the badge and cart bar listen to on their
/// own, so an add-to-cart tap never rebuilds the page body (perf
/// audit finding 1).
class CartSnapshot {
  const CartSnapshot({required this.itemCount, required this.totalPiasters});

  final int itemCount;

  /// Integer piasters, never a float (the repo money rule).
  final int totalPiasters;
}

/// One product row in the cart with its quantity.
class CartLine {
  const CartLine({required this.product, required this.quantity});

  final Product product;
  final int quantity;

  /// Integer piasters, never a float (the repo money rule).
  int get totalPiasters => product.pricePiasters * quantity;

  CartLine copyWith({int? quantity}) {
    return CartLine(product: product, quantity: quantity ?? this.quantity);
  }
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

  /// Adds one unit of [product] from [vendor].
  void addItem(Vendor vendor, Product product);

  /// Sets the quantity of one line; 0 removes the line, and a part
  /// with no lines left drops out of the cart.
  void setQuantity(String vendorId, String productId, int quantity);

  /// Empties the cart after the order is placed (tasks 5.9).
  void clear();

  /// Re-reads each part's live menu and rebuilds the lines from it, so the
  /// prices and the delivery fee the cart shows are the ones the server will
  /// charge: a moved price follows the menu, an item that is gone or sold out
  /// drops out. A vendor that cannot be read keeps what it had, so a flaky
  /// connection never empties a cart.
  Future<CartRefresh> refresh(CatalogRepository catalog);
}
