import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/cart_repository.dart';
import '../domain/catalog_repository.dart';
import '../domain/item_options.dart';
import '../domain/product.dart';
import '../domain/vendor.dart';
import 'in_memory_cart_repository.dart';

/// One line as the device keeps it between launches. Only the identity and the
/// quantity are trusted: names and prices are read again from the live menu
/// (a line with choices keeps the server's unit price it was added at, and the
/// server prices it again at checkout).
class _SavedLine {
  const _SavedLine({
    required this.vendorId,
    required this.productId,
    required this.quantity,
    this.optionIds = const [],
    this.unitPricePiasters,
  });

  final String vendorId;
  final String productId;
  final int quantity;
  final List<String> optionIds;
  final int? unitPricePiasters;
}

/// The option with [id] on [product], or null when the menu no longer has it.
ItemOption? _optionById(Product product, String id) {
  for (final group in product.optionGroups) {
    for (final option in group.options) {
      if (option.id == id) return option;
    }
  }
  return null;
}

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
  void addItem(
    Vendor vendor,
    Product product, {
    List<ChosenOption> options = const [],
    int? unitPricePiasters,
    int quantity = 1,
  }) => _inner.addItem(
    vendor,
    product,
    options: options,
    unitPricePiasters: unitPricePiasters,
    quantity: quantity,
  );

  @override
  void setQuantity(String vendorId, String lineKey, int quantity) =>
      _inner.setQuantity(vendorId, lineKey, quantity);

  @override
  CartRefresh applyQuotedPrices(List<QuotedLinePrice> lines) =>
      _inner.applyQuotedPrices(lines);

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
      final byVendor = <String, List<_SavedLine>>{};
      for (final line in saved) {
        (byVendor[line.vendorId] ??= []).add(line);
      }
      for (final entry in byVendor.entries) {
        try {
          final page = await catalog.fetchVendor(entry.key);
          final byId = {for (final product in page.products) product.id: product};
          for (final line in entry.value) {
            final product = byId[line.productId];
            if (product == null || product.soldOut) continue;
            // the choices come back from the saved row, matched against the
            // live menu: a choice the vendor removed drops the line
            final chosen = <ChosenOption>[];
            for (final id in line.optionIds) {
              final option = _optionById(product, id);
              if (option == null || !option.isAvailable) {
                chosen.clear();
                break;
              }
              chosen.add(
                ChosenOption(
                  id: option.id,
                  nameEn: option.nameEn,
                  nameAr: option.nameAr,
                  pricePiasters: option.pricePiasters,
                ),
              );
            }
            if (chosen.length != line.optionIds.length) continue;
            _inner.addItem(
              page.vendor,
              product,
              options: chosen,
              unitPricePiasters: chosen.isEmpty ? null : line.unitPricePiasters,
              quantity: line.quantity,
            );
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

  Future<List<_SavedLine>> _read() async {
    try {
      final json = await store.read();
      if (json == null) return const [];
      return [
        for (final row in (jsonDecode(json) as List).cast<Map>())
          if (row['v'] is String &&
              row['p'] is String &&
              row['q'] is int &&
              (row['q'] as int) > 0)
            _SavedLine(
              vendorId: row['v'] as String,
              productId: row['p'] as String,
              quantity: row['q'] as int,
              // a cart saved before options existed has no 'o' key
              optionIds: [
                for (final id in (row['o'] as List?) ?? const [])
                  if (id is String) id,
              ],
              unitPricePiasters: (row['u'] as num?)?.toInt(),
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
          {
            'v': part.vendor.id,
            'p': line.product.id,
            'q': line.quantity,
            if (line.options.isNotEmpty)
              'o': [for (final option in line.options) option.id],
            if (line.options.isNotEmpty) 'u': line.unitPricePiasters,
          },
    ];
    try {
      await store.write(rows.isEmpty ? null : jsonEncode(rows));
    } on Object {
      // a full disk must not break adding to the cart
    }
  }
}
