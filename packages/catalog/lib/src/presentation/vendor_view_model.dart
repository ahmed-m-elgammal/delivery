import 'package:flutter/foundation.dart' hide Category;

import '../data/fake_catalog_repository.dart';
import '../domain/catalog_repository.dart';
import '../domain/product.dart';
import '../domain/vendor_page_data.dart';

/// Vendor page state, including the in-progress fixture cart: the add
/// button updates the bottom bar for real. The view renders this and
/// forwards events; no business logic or navigation lives in the view.
class VendorViewModel extends ChangeNotifier {
  VendorViewModel({
    required this.vendorId,
    CatalogRepository? repository,
  }) : _repository = repository ?? const FakeCatalogRepository();

  final String vendorId;
  final CatalogRepository _repository;

  VendorPageData? _data;
  String? _selectedSectionId;
  bool _failed = false;
  bool _disposed = false;

  // fixture cart state (wireframe 2-vendor starts at 2 items, 95 EGP)
  int _cartItemCount = 2;
  int _cartTotalPiasters = 9500;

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

  /// Active menu section; null is the synthetic All tab.
  String? get selectedSectionId => _selectedSectionId;

  /// Cart badge count.
  int get cartItemCount => _cartItemCount;

  /// Cart total in integer piasters (the repo money rule).
  int get cartTotalPiasters => _cartTotalPiasters;

  /// Products after the active section filter.
  List<Product> get products {
    final all = _data?.products ?? const <Product>[];
    final id = _selectedSectionId;
    if (id == null) return all;
    return all.where((product) => product.sectionId == id).toList();
  }

  /// First load. Called once by the view.
  Future<void> load() async {
    if (_data != null) return;
    try {
      _data = await _repository.fetchVendor(vendorId);
      _failed = false;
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

  /// Menu section tab selection; null selects All.
  void selectSection(String? sectionId) {
    if (sectionId == _selectedSectionId) return;
    _selectedSectionId = sectionId;
    _emit();
  }

  /// Adds a product to the fixture cart; the bottom bar updates.
  void addToCart(Product product) {
    if (product.soldOut) return;
    _cartItemCount += 1;
    _cartTotalPiasters += product.pricePiasters;
    _emit();
  }
}
