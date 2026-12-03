import 'package:flutter/foundation.dart';

import '../domain/cart_repository.dart';
import '../domain/product.dart';
import '../domain/vendor.dart';
import 'fake_catalog_repository.dart';

/// Pre-backend cart: an in-memory [CartRepository]. The composition
/// root creates one instance and threads it to every screen that
/// touches the cart (MVVM audit A11).
class InMemoryCartRepository implements CartRepository {
  InMemoryCartRepository({List<CartVendorPart> seed = const []})
    : _parts = ValueNotifier(List.of(seed)) {
    _syncSnapshot();
  }

  /// Fixture cart until the backend lands (wireframe home/vendor bars
  /// start at 2 items, 95 EGP): one shawarma and one falafel sandwich
  /// from Abu Tarek.
  InMemoryCartRepository.fixture()
    : this(
        seed: [
          CartVendorPart(
            vendor: FakeCatalogRepository.fixtureVendor,
            lines: [
              CartLine(
                product: FakeCatalogRepository.fixtureProduct(
                  'chicken-shawarma',
                ),
                quantity: 1,
              ),
              CartLine(
                product: FakeCatalogRepository.fixtureProduct('falafel'),
                quantity: 1,
              ),
            ],
          ),
        ],
      );

  final ValueNotifier<List<CartVendorPart>> _parts;
  final ValueNotifier<CartSnapshot> _cart = ValueNotifier(
    const CartSnapshot(itemCount: 0, totalPiasters: 0),
  );

  @override
  ValueListenable<CartSnapshot> get cart => _cart;

  @override
  ValueListenable<List<CartVendorPart>> get parts => _parts;

  @override
  void addItem(Vendor vendor, Product product) {
    final parts = List<CartVendorPart>.of(_parts.value);
    final partIndex = parts.indexWhere((p) => p.vendor.id == vendor.id);
    if (partIndex == -1) {
      parts.add(
        CartVendorPart(
          vendor: vendor,
          lines: [CartLine(product: product, quantity: 1)],
        ),
      );
    } else {
      final part = parts[partIndex];
      final lines = List<CartLine>.of(part.lines);
      final lineIndex = lines.indexWhere((l) => l.product.id == product.id);
      if (lineIndex == -1) {
        lines.add(CartLine(product: product, quantity: 1));
      } else {
        lines[lineIndex] = lines[lineIndex].copyWith(
          quantity: lines[lineIndex].quantity + 1,
        );
      }
      parts[partIndex] = CartVendorPart(vendor: part.vendor, lines: lines);
    }
    _parts.value = parts;
    _syncSnapshot();
  }

  @override
  void setQuantity(String vendorId, String productId, int quantity) {
    final parts = List<CartVendorPart>.of(_parts.value);
    final partIndex = parts.indexWhere((p) => p.vendor.id == vendorId);
    if (partIndex == -1) return;
    final part = parts[partIndex];
    final lines = List<CartLine>.of(part.lines);
    final lineIndex = lines.indexWhere((l) => l.product.id == productId);
    if (lineIndex == -1) return;
    if (quantity <= 0) {
      lines.removeAt(lineIndex);
    } else {
      lines[lineIndex] = lines[lineIndex].copyWith(quantity: quantity);
    }
    if (lines.isEmpty) {
      parts.removeAt(partIndex);
    } else {
      parts[partIndex] = CartVendorPart(vendor: part.vendor, lines: lines);
    }
    _parts.value = parts;
    _syncSnapshot();
  }

  @override
  void clear() {
    if (_parts.value.isEmpty) return;
    _parts.value = const [];
    _syncSnapshot();
  }

  /// Keeps the badge/bar summary equal to the parts, so the two
  /// listenables can never show different carts.
  void _syncSnapshot() {
    _cart.value = CartSnapshot(
      itemCount: _parts.value.fold(0, (sum, p) => sum + p.itemCount),
      totalPiasters: _parts.value.fold(0, (sum, p) => sum + p.subtotalPiasters),
    );
  }
}
