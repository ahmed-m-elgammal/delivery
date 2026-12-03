import 'package:flutter/foundation.dart';

import '../domain/cart_repository.dart';

/// Pre-backend cart: an in-memory [CartRepository]. The composition
/// root creates one instance and threads it to every screen that
/// touches the cart (MVVM audit A11).
class InMemoryCartRepository implements CartRepository {
  InMemoryCartRepository({
    CartSnapshot seed = const CartSnapshot(itemCount: 0, totalPiasters: 0),
  }) : _cart = ValueNotifier(seed);

  /// Fixture cart until the backend lands (wireframe 2-vendor starts
  /// at 2 items, 95 EGP).
  InMemoryCartRepository.fixture()
    : this(seed: const CartSnapshot(itemCount: 2, totalPiasters: 9500));

  final ValueNotifier<CartSnapshot> _cart;

  @override
  ValueListenable<CartSnapshot> get cart => _cart;

  @override
  void addItem(int pricePiasters) {
    final current = _cart.value;
    _cart.value = CartSnapshot(
      itemCount: current.itemCount + 1,
      totalPiasters: current.totalPiasters + pricePiasters,
    );
  }
}
