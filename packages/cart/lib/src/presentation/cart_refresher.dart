import 'package:catalog/catalog.dart';
import 'package:flutter/foundation.dart';

/// The cart's read of the live menu, kept out of the view model so the view
/// model stays about the order.
///
/// It runs once when the cart opens, so the cart's line prices and its
/// availability are the live menu's, and again after a refusal that means the
/// menu moved under the cart. What the customer is charged is the quote's
/// number (0079, 0167), not this read's: this one keeps the cart honest about
/// what is still on sale and what it costs now, and the quote is what prices
/// the order. Neither of them promises the number at the tap, which is why the
/// tap prices the cart again and place_order holds the total it showed (0366).
/// A read that fails leaves the cart as it is: the server still prices the
/// order, and an offline customer is not left with an empty cart.
class CartRefresher {
  CartRefresher({
    required this.cart,
    required this.catalog,
    required this.onChanged,
    required this.canRefresh,
  });

  /// The cart seam the read rewrites.
  final CartRepository cart;

  /// The live menu; null on a build without a backend, where nothing is read
  /// and Place order is enabled at once.
  final CatalogRepository? catalog;

  /// Told when the flags move, so the screen redraws.
  final VoidCallback onChanged;

  /// False when there is nothing to read (an empty cart, or one already
  /// placed).
  final bool Function() canRefresh;

  bool _refreshing = false;
  bool _readOnOpen = false;
  bool _changed = false;

  /// True while the menu is being read; Place order waits for it.
  bool get refreshing => _refreshing;

  /// True when the last read changed what the cart holds (a price moved, a
  /// line dropped); the screen says so above the totals.
  bool get linesChanged => _changed;

  /// Reads the live menu. [force] reads again even when the cart was already
  /// read when it opened, for a refusal that moved the menu.
  Future<void> refresh({bool force = false}) async {
    final menu = catalog;
    if (menu == null || _refreshing || !canRefresh()) return;
    if (_readOnOpen && !force) return;
    _refreshing = true;
    onChanged();
    try {
      final result = await cart.refresh(menu);
      if (result.changed) _changed = true;
    } on Object {
      // the cart keeps the lines it has
    }
    _readOnOpen = true;
    _refreshing = false;
    onChanged();
  }

  /// A price the server quoted moved a line, or the quote dropped one: the
  /// customer gets the same notice a menu price change gives.
  void noteLinesMoved() {
    if (_changed) return;
    _changed = true;
    onChanged();
  }

  /// The cart was placed: the next cart starts with nothing to explain.
  void clear() => _changed = false;
}
