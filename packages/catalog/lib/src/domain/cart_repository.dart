import 'package:flutter/foundation.dart';

/// Immutable cart summary the badge and cart bar listen to on their
/// own, so an add-to-cart tap never rebuilds the page body (perf
/// audit finding 1).
class CartSnapshot {
  const CartSnapshot({required this.itemCount, required this.totalPiasters});

  final int itemCount;

  /// Integer piasters, never a float (the repo money rule).
  final int totalPiasters;
}

/// Cart state seam (MVVM audit A11): the vendor page only mutates the
/// cart through this interface, so the composition root owns the
/// instance and can seed it, share it with the cart screen, or back it
/// with the real backend later.
abstract interface class CartRepository {
  /// Live cart summary; widgets listen narrowly to this.
  ValueListenable<CartSnapshot> get cart;

  /// Adds one item at [pricePiasters].
  void addItem(int pricePiasters);
}
