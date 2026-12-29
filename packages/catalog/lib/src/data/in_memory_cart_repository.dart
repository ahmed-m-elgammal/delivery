import 'package:flutter/foundation.dart';

import '../domain/cart_repository.dart';
import '../domain/catalog_repository.dart';
import '../domain/product.dart';
import '../domain/vendor.dart';
import '../domain/weight_option.dart';
import '../domain/vendor_page_data.dart';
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

  /// Kept in memory only: this cart has no store behind it, so there is nowhere
  /// for a chosen time to survive a restart. The seam is still the same one, so
  /// a test can hand a time in and see it come back.
  @override
  DateTime? get savedSlot => _savedSlot;
  DateTime? _savedSlot;

  @override
  Future<void> saveSlot(DateTime? slot) async {
    _savedSlot = slot;
  }

  @override
  void addItem(
    Vendor vendor,
    Product product, {
    List<ChosenOption> options = const [],
    int? unitPricePiasters,
    int quantity = 1,
    WeightOption? weightOption,
  }) {
    if (quantity < 1) return;
    final key = cartLineKey(
      product.id,
      [for (final o in options) o.id],
      weightOptionId: weightOption?.id,
    );
    final fresh = CartLine(
      product: product,
      quantity: quantity,
      options: options,
      serverUnitPricePiasters: unitPricePiasters,
      weightOption: weightOption,
    );
    final parts = List<CartVendorPart>.of(_parts.value);
    final partIndex = parts.indexWhere((p) => p.vendor.id == vendor.id);
    if (partIndex == -1) {
      parts.add(CartVendorPart(vendor: vendor, lines: [fresh]));
    } else {
      final part = parts[partIndex];
      final lines = List<CartLine>.of(part.lines);
      // the same item with different choices is a different line (flow 1.4)
      final lineIndex = lines.indexWhere((l) => l.key == key);
      if (lineIndex == -1) {
        lines.add(fresh);
      } else {
        lines[lineIndex] = lines[lineIndex].copyWith(
          quantity: lines[lineIndex].quantity + quantity,
        );
      }
      parts[partIndex] = CartVendorPart(vendor: part.vendor, lines: lines);
    }
    _parts.value = parts;
    _syncSnapshot();
  }

  @override
  void setQuantity(String vendorId, String lineKey, int quantity) {
    final parts = List<CartVendorPart>.of(_parts.value);
    final partIndex = parts.indexWhere((p) => p.vendor.id == vendorId);
    if (partIndex == -1) return;
    final part = parts[partIndex];
    final lines = List<CartLine>.of(part.lines);
    final lineIndex = lines.indexWhere((l) => l.key == lineKey);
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
  CartRefresh applyQuotedPrices(List<QuotedLinePrice> lines) {
    if (lines.isEmpty) return const CartRefresh();
    final byKey = <String, int>{
      for (final line in lines)
        cartLineKey(
          line.variantId,
          line.optionIds,
          weightOptionId: line.weightOptionId,
        ): line.unitPricePiasters,
    };
    final dropped = <String>[];
    var priceChanged = false;
    final parts = <CartVendorPart>[];
    for (final part in _parts.value) {
      final kept = <CartLine>[];
      for (final line in part.lines) {
        final price = byKey[line.key];
        // the quote did not price this line: the server will not sell it as it
        // stands, so the cart stops offering it
        if (price == null) {
          dropped.add(line.product.id);
          continue;
        }
        if (price != line.unitPricePiasters) priceChanged = true;
        kept.add(line.withServerPrice(price));
      }
      if (kept.isEmpty) continue;
      parts.add(CartVendorPart(vendor: part.vendor, lines: kept));
    }
    // nothing moved: leave the cart alone, so a quote that agrees with the cart
    // does not redraw it (and does not ask for another quote)
    if (!priceChanged && dropped.isEmpty) return const CartRefresh();
    _parts.value = parts;
    _syncSnapshot();
    return CartRefresh(droppedProductIds: dropped, priceChanged: priceChanged);
  }

  @override
  @override
  ValueListenable<Object?> get storeFailure => _noStoreFailure;

  /// A cart with no device behind it cannot fail to write one.
  static final ValueNotifier<Object?> _noStoreFailure = ValueNotifier<Object?>(
    null,
  );

  @override
  Future<void> saveNow() async {}

  @override
  void clear() {
    // the saved time goes with the lines, exactly as the persistent cart does
    // (its clear() drops both): a double that kept a slot the real one drops
    // would let a test pass over a cart that hands a stale time to the next
    // shop
    _savedSlot = null;
    if (_parts.value.isEmpty) return;
    _parts.value = const [];
    _syncSnapshot();
  }

  @override
  Future<CartRefresh> refresh(CatalogRepository catalog) async {
    if (_parts.value.isEmpty) return const CartRefresh();
    // Every vendor's menu is read first, all of them at once, into a map: the
    // cart is not touched until the last read has landed, so the reads cannot
    // overwrite what the customer does while they are open.
    final pages = <String, VendorPageData?>{};
    await Future.wait([
      for (final part in _parts.value)
        catalog.fetchVendor(part.vendor.id).then<void>(
          (page) => pages[part.vendor.id] = page,
          // offline or a failed read: the map says so, and the lines stay
          onError: (Object _) => pages[part.vendor.id] = null,
        ),
    ]);

    final dropped = <String>[];
    var priceChanged = false;
    var vendorChanged = false;
    final parts = <CartVendorPart>[];
    // From here to the assignment there is no await: the cart is read and written
    // in one pass over the cart as it stands now, so a removal, an add, a
    // quantity change or a clear made while the reads were open is what gets
    // written back rather than what was there before them.
    for (final part in _parts.value) {
      final page = pages[part.vendor.id];
      if (page == null) {
        // the read failed, or this vendor joined the cart after the reads were
        // issued: the customer's lines stay exactly as they left them
        parts.add(part);
        continue;
      }
      if (page.vendor.deliveryFeePiasters != part.vendor.deliveryFeePiasters ||
          page.vendor.status != part.vendor.status ||
          page.vendor.branchName != part.vendor.branchName ||
          page.vendor.branchAddress != part.vendor.branchAddress) {
        vendorChanged = true;
      }
      final byId = {for (final product in page.products) product.id: product};
      final lines = <CartLine>[];
      for (final line in part.lines) {
        final fresh = byId[line.product.id];
        // an item that is gone, sold out, or no longer offers a choice this
        // line made: the customer is told rather than sent a different item
        if (fresh == null || fresh.soldOut || !line.choicesStillOffered(fresh)) {
          dropped.add(line.product.id);
          continue;
        }
        if (fresh.pricePiasters != line.product.pricePiasters) {
          priceChanged = true;
        }
        lines.add(line.withProduct(fresh));
      }
      // a part with nothing left to sell drops out of the cart
      if (lines.isEmpty) continue;
      parts.add(CartVendorPart(vendor: page.vendor, lines: lines));
    }
    _parts.value = parts;
    _syncSnapshot();
    return CartRefresh(
      droppedProductIds: dropped,
      priceChanged: priceChanged,
      vendorChanged: vendorChanged,
    );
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
