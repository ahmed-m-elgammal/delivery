import 'package:flutter/foundation.dart';

import 'package:catalog/catalog.dart';

/// Cart screen state: the view renders this and forwards events; no
/// business logic or navigation lives in the view. All money is
/// integer piasters (the repo money rule); the view formats with
/// AppNumberFormat.egpFromPiasters, never ad hoc.
class CartViewModel extends ChangeNotifier {
  CartViewModel({required this._cartRepository}) {
    _cartRepository.parts.addListener(_emit);
  }

  final CartRepository _cartRepository;
  bool _disposed = false;
  String _note = '';

  @override
  void dispose() {
    _disposed = true;
    _cartRepository.parts.removeListener(_emit);
    super.dispose();
  }

  void _emit() {
    // cart mutations can land after the view is gone (back pressed)
    if (!_disposed) notifyListeners();
  }

  /// Live vendor parts (schema-v1: one part per vendor; single-vendor
  /// by default, multi-vendor behind the feature flag, tasks 1.10).
  List<CartVendorPart> get parts => _cartRepository.parts.value;

  /// True when nothing is in the cart (view shows the empty state,
  /// Ali 52390653).
  bool get isEmpty => parts.isEmpty;

  /// Sum of all line totals in integer piasters.
  int get itemsSubtotalPiasters =>
      parts.fold(0, (sum, part) => sum + part.subtotalPiasters);

  /// Sum of each part's vendor delivery fee in integer piasters.
  int get deliveryPiasters =>
      parts.fold(0, (sum, part) => sum + part.vendor.deliveryFeePiasters);

  /// Grand total in integer piasters.
  int get totalPiasters => itemsSubtotalPiasters + deliveryPiasters;

  /// The order-level "Special request" note (Ali, 3 Dec; per-item
  /// notes deferred). Lives in the view model until the checkout
  /// backend lands.
  String get note => _note;

  /// Special request field callback.
  void setNote(String note) {
    if (note == _note) return;
    _note = note;
    _emit();
  }

  /// Quantity stepper callback; 0 removes the line (parent-approved
  /// deviation from the static wireframe rows, tasks 1.10 requires
  /// quantity editing).
  void setQuantity(String vendorId, String productId, int quantity) {
    _cartRepository.setQuantity(vendorId, productId, quantity);
  }
}
