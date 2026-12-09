import 'package:flutter/foundation.dart' hide Category;
import 'package:core/core.dart';

import '../domain/cart_repository.dart';
import '../domain/catalog_repository.dart';
import '../domain/menu_section_group.dart';
import '../domain/product.dart';
import '../domain/vendor_page_data.dart';

/// What an add tap did, so the view knows whether it has to ask before the
/// cart is replaced.
enum AddToCartOutcome {
  /// The line went into the cart.
  added,

  /// The cart already holds another vendor's items, so nothing changed: the
  /// view asks "Start a new cart?" and only an explicit yes replaces it.
  otherVendorInCart,
}

/// Vendor page state, including the in-progress fixture cart: the add
/// button updates the bottom bar for real. The view renders this and
/// forwards events; no business logic or navigation lives in the view.
class VendorViewModel extends ChangeNotifier {
  VendorViewModel({
    required this.vendorId,
    required this._repository,
    required this._cartRepository,
  });

  final String vendorId;
  final CatalogRepository _repository;
  final CartRepository _cartRepository;

  VendorPageData? _data;
  String? _selectedSectionId;
  List<Product> _products = const [];
  List<MenuSectionGroup> _groups = const [];
  bool _failed = false;
  bool _offline = false;
  bool _disposed = false;

  /// Live cart summary from the injected cart repository (A11); a
  /// narrow listenable: only the badge and cart bar rebuild on add.
  ValueListenable<CartSnapshot> get cart => _cartRepository.cart;

  /// Live cart lines, so each menu row can show how many of its product are
  /// already in the cart. Same underlying state as [cart].
  ValueListenable<List<CartVendorPart>> get parts => _cartRepository.parts;

  /// How many of [productId] the cart holds right now.
  int quantityOf(List<CartVendorPart> cartParts, String productId) {
    for (final part in cartParts) {
      for (final line in part.lines) {
        if (line.product.id == productId) return line.quantity;
      }
    }
    return 0;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _emit() {
    // async loads can finish after the view is gone (back pressed)
    if (!_disposed) notifyListeners();
  }

  /// Null while the first load is in flight.
  VendorPageData? get data => _data;

  /// True when the last load failed (view shows the error state).
  bool get failed => _failed;

  /// True when the last failure was a connection failure, so the screen
  /// shows the offline state instead of the generic error (tasks 5.21).
  bool get offline => _offline;

  /// Active menu section; null is the synthetic All tab.
  String? get selectedSectionId => _selectedSectionId;

  /// Products after the active section filter. Cached: recomputed on
  /// load and section change only, never per build (perf audit 4).
  List<Product> get products => _products;

  /// Sections with their products, grouped here so the view only
  /// renders (MVVM audit A2). Empty sections drop out.
  List<MenuSectionGroup> get groups => _groups;

  void _refilter() {
    final data = _data;
    final id = _selectedSectionId;
    if (data == null) {
      _products = const [];
      _groups = const [];
      return;
    }
    _products = id == null
        ? data.products
        : data.products.where((p) => p.sectionId == id).toList();
    _groups = [
      for (final section in data.sections)
        if (id == null || section.id == id)
          if (_products.any((p) => p.sectionId == section.id))
            MenuSectionGroup(
              section: section,
              products: _products
                  .where((p) => p.sectionId == section.id)
                  .toList(),
            ),
    ];
  }

  /// First load. Called once by the view.
  Future<void> load() async {
    if (_data != null) return;
    try {
      _data = await _repository.fetchVendor(vendorId);
      _failed = false;
      _refilter();
    } catch (error) {
      _failed = true;
      _offline = isOfflineFailure(error);
    }
    _emit();
  }

  /// Error-state retry.
  Future<void> retry() async {
    _failed = false;
    _offline = false;
    _data = null;
    _emit();
    await load();
  }

  /// Pull to refresh: re-reads the vendor and its menu without dropping the
  /// page to the skeleton, keeping the customer's section choice.
  Future<void> refresh() async {
    try {
      _data = await _repository.fetchVendor(vendorId);
      _failed = false;
      _offline = false;
      _refilter();
    } catch (error) {
      // keep what is on screen; a failed pull only flips the flags
      _failed = _data == null;
      _offline = isOfflineFailure(error);
    }
    _emit();
  }

  /// Menu section chip selection; null selects All.
  void selectSection(String? sectionId) {
    if (sectionId == _selectedSectionId) return;
    _selectedSectionId = sectionId;
    _refilter();
    _emit();
  }

  /// Adds a product to the cart; only the badge and cart bar rebuild
  /// (the page body is not notified).
  ///
  /// One vendor per cart (Ali, 9 Dec 2026, Telegram 84150019 point 5; the
  /// server's `multi_vendor_cart_enabled` is off, and place_order refuses a
  /// second vendor). A cart that holds another vendor is left alone here: the
  /// customer is asked first, because emptying a cart is their call.
  AddToCartOutcome addToCart(Product product) {
    final vendor = _data?.vendor;
    if (product.soldOut || vendor == null) return AddToCartOutcome.added;
    if (_holdsOtherVendor(vendor.id)) return AddToCartOutcome.otherVendorInCart;
    _cartRepository.addItem(vendor, product);
    return AddToCartOutcome.added;
  }

  /// Replaces the cart with this vendor's product, after the customer said yes
  /// to "Start a new cart?".
  void startNewCart(Product product) {
    final vendor = _data?.vendor;
    if (product.soldOut || vendor == null) return;
    _cartRepository.clear();
    _cartRepository.addItem(vendor, product);
  }

  /// True when the cart holds lines from a vendor other than [vendorId].
  bool _holdsOtherVendor(String vendorId) => _cartRepository.parts.value.any(
    (part) => part.vendor.id != vendorId && part.lines.isNotEmpty,
  );

  /// Sets how many of [product] the cart holds; 0 removes the line.
  void setQuantity(Product product, int quantity) {
    _cartRepository.setQuantity(vendorId, product.id, quantity);
  }
}
