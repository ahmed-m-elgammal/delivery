import 'package:flutter/foundation.dart' hide Category;

import '../domain/catalog_repository.dart';
import '../domain/menu_section_group.dart';
import '../domain/product.dart';
import '../domain/vendor_page_data.dart';

/// Immutable cart summary the badge and cart bar listen to on their
/// own, so an add-to-cart tap never rebuilds the page body (perf
/// audit finding 1).
class CartSnapshot {
  const CartSnapshot({required this.itemCount, required this.totalPiasters});

  final int itemCount;

  /// Integer piasters, never a float (the repo money rule).
  final int totalPiasters;
}

/// Vendor page state, including the in-progress fixture cart: the add
/// button updates the bottom bar for real. The view renders this and
/// forwards events; no business logic or navigation lives in the view.
class VendorViewModel extends ChangeNotifier {
  VendorViewModel({required this.vendorId, required this._repository});

  final String vendorId;
  final CatalogRepository _repository;

  VendorPageData? _data;
  String? _selectedSectionId;
  List<Product> _products = const [];
  List<MenuSectionGroup> _groups = const [];
  bool _failed = false;
  bool _disposed = false;

  /// Fixture cart (wireframe 2-vendor starts at 2 items, 95 EGP). A
  /// narrow listenable: only the badge and cart bar rebuild on add.
  final ValueNotifier<CartSnapshot> cart = ValueNotifier(
    const CartSnapshot(itemCount: 2, totalPiasters: 9500),
  );

  @override
  void dispose() {
    _disposed = true;
    cart.dispose();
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
    } catch (_) {
      _failed = true;
    }
    _emit();
  }

  /// Error-state retry.
  Future<void> retry() async {
    _failed = false;
    _data = null;
    _emit();
    await load();
  }

  /// Menu section chip selection; null selects All.
  void selectSection(String? sectionId) {
    if (sectionId == _selectedSectionId) return;
    _selectedSectionId = sectionId;
    _refilter();
    _emit();
  }

  /// Adds a product to the fixture cart; only the badge and cart bar
  /// rebuild (the page body is not notified).
  void addToCart(Product product) {
    if (product.soldOut) return;
    final current = cart.value;
    cart.value = CartSnapshot(
      itemCount: current.itemCount + 1,
      totalPiasters: current.totalPiasters + product.pricePiasters,
    );
  }
}
