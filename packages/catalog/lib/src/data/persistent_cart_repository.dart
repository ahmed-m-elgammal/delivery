import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/cart_repository.dart';
import '../domain/catalog_repository.dart';
import '../domain/item_options.dart';
import '../domain/product.dart';
import '../domain/vendor.dart';
import '../domain/weight_option.dart';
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
    this.weightOptionId,
    this.optionIds = const [],
    this.unitPricePiasters,
  });

  final String vendorId;
  final String productId;
  final int quantity;

  /// The amount a weighed line was for (weight_options.id), or null.
  final String? weightOptionId;
  final List<String> optionIds;
  final int? unitPricePiasters;
}

/// What the device kept: the lines, and the time the order was for (0352).
class _SavedCart {
  const _SavedCart({this.lines = const [], this.slot});

  final List<_SavedLine> lines;

  /// The chosen delivery time, or null for an order for now.
  final DateTime? slot;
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

  /// The time this cart is for, as the device holds it. Read with the lines by
  /// [restore] and written back with them, so the two cannot be kept apart.
  @override
  DateTime? get savedSlot => _savedSlot;
  DateTime? _savedSlot;

  @override
  Future<void> saveSlot(DateTime? slot) async {
    if (slot == _savedSlot) return;
    _savedSlot = slot;
    await _save();
  }

  /// The last write to the device that failed, or null when the last one
  /// landed. Read by the cart screen: a clear that could not reach the device
  /// leaves the old cart there to come back on the next launch.
  @override
  ValueListenable<Object?> get storeFailure => _storeFailure;
  final ValueNotifier<Object?> _storeFailure = ValueNotifier<Object?>(null);

  @override
  Future<void> saveNow() => _save();

  /// A placed order spends the cart and the time it was for (0352).
  @override
  void clear() {
    // the inner clear notifies the parts listener only when there was
    // something to clear, and that listener is what writes the empty cart:
    // asking for the write again here made every clear two writes
    final wasEmpty = _inner.parts.value.isEmpty;
    _savedSlot = null;
    _inner.clear();
    if (wasEmpty) unawaited(_save());
  }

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
    WeightOption? weightOption,
  }) => _inner.addItem(
    vendor,
    product,
    options: options,
    unitPricePiasters: unitPricePiasters,
    quantity: quantity,
    weightOption: weightOption,
  );

  @override
  void setQuantity(String vendorId, String lineKey, int quantity) =>
      _inner.setQuantity(vendorId, lineKey, quantity);

  @override
  CartRefresh applyQuotedPrices(List<QuotedLinePrice> lines) =>
      _inner.applyQuotedPrices(lines);

  /// Same re-read as [restore], on a cart the customer already has: the lines
  /// it drops are saved, so the next launch starts from the live menu too.
  @override
  Future<CartRefresh> refresh(CatalogRepository catalog) =>
      _inner.refresh(catalog);

  /// Refills the cart from what was saved, reading each vendor's live menu.
  /// A vendor that cannot be read, an item that is gone or sold out is
  /// dropped. Never throws: a bad store or an offline start gives an empty
  /// cart.
  ///
  /// The time the order was for comes back with the lines; whether it is still
  /// a time is not this class's call (it has no clock and no server), so it is
  /// handed up as it was saved and judged by the one rule that judges a tap.
  Future<void> restore(CatalogRepository catalog) async {
    _restoring = true;
    try {
      final saved = await _read();
      _savedSlot = saved.slot;
      final byVendor = <String, List<_SavedLine>>{};
      for (final line in saved.lines) {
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
            WeightOption? amount;
            if (line.weightOptionId != null) {
              for (final option in product.weightOptions) {
                if (option.id == line.weightOptionId) amount = option;
              }
              // the shop stopped selling that amount (QA fault 4): the line is
              // kept with no amount, so the quote refuses it and the customer
              // is told which amount to pick. Dropping it would delete their
              // choice without a word, and a cart that changes under them is
              // the one thing they cannot act on (Ali's rule on the banner).
            }
            _inner.addItem(
              page.vendor,
              product,
              options: chosen,
              unitPricePiasters:
                  chosen.isEmpty && amount == null
                      ? null
                      : line.unitPricePiasters,
              quantity: line.quantity,
              weightOption: amount,
            );
          }
        } on Object {
          // this vendor is skipped
        }
      }
      // nothing left to order: a time with no cart is not a checkout
      if (_inner.parts.value.isEmpty) _savedSlot = null;
    } finally {
      _restoring = false;
    }
    await _save();
  }

  Future<_SavedCart> _read() async {
    try {
      final json = await store.read();
      if (json == null) return const _SavedCart();
      final decoded = jsonDecode(json);
      // a cart saved before the time was kept is a bare list of lines
      final rows = decoded is Map ? decoded['lines'] : decoded;
      return _SavedCart(
        lines: [
          for (final row in (rows as List).cast<Map>())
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
                weightOptionId: row['w'] is String ? row['w'] as String : null,
              ),
        ],
        // the device's own wall clock, saved and read back as it was: a time
        // the customer picked is a local time, not an instant in another zone
        slot: decoded is Map && decoded['slot'] is String
            ? DateTime.tryParse(decoded['slot'] as String)
            : null,
      );
    } on Object {
      return const _SavedCart();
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
            // the price is kept whenever there is one, not only for a line with
            // choices: a weighed line usually has none, and without this a
            // restart read its price back as null and fell back to the kilo
            // price (reviewer fault A2)
            if (line.options.isNotEmpty || line.weightOption != null)
              'u': line.unitPricePiasters,
            // the amount a weighed line is for: without it a cart that comes
            // back after a restart would be a weighed line with no amount,
            // which the server refuses
            if (line.weightOption != null) 'w': line.weightOption!.id,
          },
    ];
    try {
      if (rows.isEmpty) {
        await store.write(null);
      } else {
        await store.write(
          jsonEncode({
            'lines': rows,
            if (_savedSlot != null) 'slot': _savedSlot!.toIso8601String(),
          }),
        );
      }
      _storeFailure.value = null;
    } on Object catch (error) {
      // a full disk must not break adding to the cart, but it must not pass in
      // silence either: the device copy is now older than the cart on screen,
      // and an empty cart that failed to write comes back on the next launch
      _storeFailure.value = error;
    }
  }
}
