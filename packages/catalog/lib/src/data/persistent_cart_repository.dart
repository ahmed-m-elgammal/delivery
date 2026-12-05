import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/cart_repository.dart';
import '../domain/catalog_repository.dart';
import '../domain/product.dart';
import '../domain/vendor.dart';
import 'in_memory_cart_repository.dart';

/// Where the cart's lines are kept between launches: a JSON string.
abstract interface class CartStore {
  Future<String?> read();
  Future<void> write(String? json);
}

/// Keeps the cart on the device with shared_preferences.
class PrefsCartStore implements CartStore {
  static const _key = 'cart_lines';

  @override
  Future<String?> read() async =>
      (await SharedPreferences.getInstance()).getString(_key);

  @override
  Future<void> write(String? json) async {
    final prefs = await SharedPreferences.getInstance();
    if (json == null) {
      await prefs.remove(_key);
    } else {
      await prefs.setString(_key, json);
    }
  }
}

/// A cart that survives an app restart. It stores only which vendor, which
/// product (variant) and how many; names and prices are read again from the
/// live menu by [restore], so a price change or a sold-out item is never
/// out of date. The server still prices the order at checkout.
class PersistentCartRepository implements CartRepository {
  PersistentCartRepository({required this.store}) {
    _inner.parts.addListener(_save);
  }

  final CartStore store;
  final InMemoryCartRepository _inner = InMemoryCartRepository();
  bool _restoring = false;

  @override
  ValueListenable<CartSnapshot> get cart => _inner.cart;

  @override
  ValueListenable<List<CartVendorPart>> get parts => _inner.parts;

  @override
  void addItem(Vendor vendor, Product product) =>
      _inner.addItem(vendor, product);

  @override
  void setQuantity(String vendorId, String productId, int quantity) =>
      _inner.setQuantity(vendorId, productId, quantity);

  @override
  void clear() => _inner.clear();

  /// Same re-read as [restore], on a cart the customer already has: the lines
  /// it drops are saved, so the next launch starts from the live menu too.
  @override
  Future<CartRefresh> refresh(CatalogRepository catalog) =>
      _inner.refresh(catalog);

  /// Refills the cart from what was saved, reading each vendor's live menu.
  /// A vendor that cannot be read, an item that is gone or sold out is
  /// dropped. Never throws: a bad store or an offline start gives an empty
  /// cart.
  Future<void> restore(CatalogRepository catalog) async {
    _restoring = true;
    try {
      final saved = await _read();
      final byVendor = <String, Map<String, int>>{};
      for (final line in saved) {
        (byVendor[line.vendorId] ??= {})[line.productId] = line.quantity;
      }
      for (final entry in byVendor.entries) {
        try {
          final page = await catalog.fetchVendor(entry.key);
          for (final product in page.products) {
            final quantity = entry.value[product.id];
            if (quantity == null || product.soldOut) continue;
            for (var i = 0; i < quantity; i++) {
              _inner.addItem(page.vendor, product);
            }
          }
        } on Object {
          // this vendor is skipped
        }
      }
    } finally {
      _restoring = false;
    }
    await _save();
  }

  Future<List<({String vendorId, String productId, int quantity})>>
  _read() async {
    try {
      final json = await store.read();
      if (json == null) return const [];
      return [
        for (final row in (jsonDecode(json) as List).cast<Map>())
          if (row['v'] is String &&
              row['p'] is String &&
              row['q'] is int &&
              (row['q'] as int) > 0)
            (
              vendorId: row['v'] as String,
              productId: row['p'] as String,
              quantity: row['q'] as int,
            ),
      ];
    } on Object {
      return const [];
    }
  }

  Future<void> _save() async {
    if (_restoring) return;
    final rows = [
      for (final part in _inner.parts.value)
        for (final line in part.lines)
          {'v': part.vendor.id, 'p': line.product.id, 'q': line.quantity},
    ];
    try {
      await store.write(rows.isEmpty ? null : jsonEncode(rows));
    } on Object {
      // a full disk must not break adding to the cart
    }
  }
}
