import 'package:flutter/foundation.dart';

import 'package:catalog/catalog.dart';
import 'package:orders/orders.dart';
import 'package:promo/promo.dart';

import 'cart_quote_reader.dart';
import 'cart_refresher.dart';
import 'order_lines.dart';
import 'checkout_failure_text.dart';

/// Cart screen state: the view renders this and forwards events; no
/// business logic or navigation lives in the view. All money is
/// integer piasters (the repo money rule); the view formats with
/// AppNumberFormat.egpFromPiasters, never ad hoc.
class CartViewModel extends ChangeNotifier {
  CartViewModel({
    required this._cartRepository,
    required this._promoRepository,
    required this._ordersRepository,
    CatalogRepository? catalog,
    CartQuoteSource? quoteSource,
  }) {
    _cartRepository.parts.addListener(_onCartChanged);
    _refresher = CartRefresher(
      cart: _cartRepository,
      catalog: catalog,
      onChanged: _emit,
      canRefresh: () => !isEmpty && _placedOrder == null,
    );
    _quoteReader = CartQuoteReader(source: quoteSource, onChanged: _emit);
    _quoteReader.read(_cartRepository.parts.value, _fulfilment);
  }

  final CartRepository _cartRepository;
  final PromoRepository _promoRepository;
  final OrdersRepository _ordersRepository;

  /// The live-menu read behind [refreshParts].
  late final CartRefresher _refresher;

  /// The fee the server will charge (0079).
  late final CartQuoteReader _quoteReader;

  bool _disposed = false;
  bool _refreshAfterFailure = false;
  String _note = '';
  PromoPrice? _appliedPromo;
  int _promoToken = 0;
  bool _promoApplying = false;
  bool _promoInvalid = false;
  bool _placing = false;
  bool _placementFailed = false;

  /// One key per checkout attempt (0108). Made when the attempt starts and
  /// kept across retries, so a checkout whose reply was lost is answered with
  /// the order it already placed instead of a second one. A cart that changed
  /// is a new attempt and gets a new key.
  String? _checkoutKey;
  String? _placementFailureCode;
  ActiveOrderSummary? _placedOrder;
  Fulfilment _fulfilment = Fulfilment.delivery;

  @override
  void dispose() {
    _disposed = true;
    _cartRepository.parts.removeListener(_onCartChanged);
    super.dispose();
  }

  void _emit() {
    // cart mutations can land after the view is gone (back pressed)
    if (!_disposed) notifyListeners();
  }

  /// A cart change moves the totals, so an applied code has to be priced
  /// again by the backend: the customer must see what they will pay.
  void _onCartChanged() {
    // what is being bought changed, so this is a different checkout: a retry
    // must not be answered with an order for the cart as it was before
    _checkoutKey = null;
    // pickup collects from one branch: a cart that grew a second vendor can no
    // longer be collected, so the screen falls back to delivery instead of
    // sending an order the backend will refuse
    if (!pickupAvailable) _fulfilment = Fulfilment.delivery;
    _emit();
    _quoteReader.read(parts, _fulfilment);
    if (_appliedPromo != null) _repriceApplied();
  }

  /// Delivered to the address, or collected from the branch (0045).
  Fulfilment get fulfilment => _fulfilment;

  /// True when the customer is collecting the order.
  bool get pickup => _fulfilment == Fulfilment.pickup;

  /// Pickup collects from one branch (rules-v1 Q37, 0045), and only a vendor
  /// with an active branch has somewhere to collect from. False disables the
  /// choice rather than letting the backend refuse.
  bool get pickupAvailable =>
      parts.length <= 1 && (parts.isEmpty || parts.first.vendor.hasBranch);

  /// Delivery or pickup choice callback. An unavailable pickup is ignored, so
  /// the screen cannot set a state the backend would refuse.
  void setFulfilment(Fulfilment value) {
    if (value == _fulfilment) return;
    if (value == Fulfilment.pickup && !pickupAvailable) return;
    _fulfilment = value;
    _emit();
    _quoteReader.read(parts, _fulfilment);
    // the fee the backend prices a code against changed with the choice
    if (_appliedPromo != null) _repriceApplied();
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

  /// Sum of each part's vendor delivery fee in integer piasters. A pickup order
  /// is collected, so it has no delivery fee (0045).
  int get deliveryPiasters =>
      _quoteReader.feePiasters ??
      (pickup
          ? 0
          : parts.fold(0, (sum, part) => sum + part.vendor.deliveryFeePiasters));

  bool get quoteReading => _quoteReader.reading;

  /// Discount from the applied promo in integer piasters (0 when no
  /// promo applies). The backend's number, never computed here.
  int get discountPiasters => _appliedPromo?.discountTotalPiasters ?? 0;

  /// Grand total in integer piasters, after the promo discount.
  int get totalPiasters =>
      itemsSubtotalPiasters + deliveryPiasters - discountPiasters;

  /// The applied promo and what the backend says it is worth, or null
  /// (tasks 5.9/5.10 promo apply flow).
  PromoPrice? get appliedPromo => _appliedPromo;

  /// The cart as the promo engine takes it: one line per vendor part.
  List<PromoLine> get _promoLines => [
    for (final part in parts)
      PromoLine(
        vendorId: part.vendor.id,
        lineTotalPiasters: part.subtotalPiasters,
      ),
  ];

  /// Prices a code against the current cart. The backend is the only place
  /// a discount is computed, so this is the only way the cart gets one.
  Future<PromoPrice?> _pricePromo(String code) => _promoRepository.price(
    code: code,
    lines: _promoLines,
    deliveryFeePiasters: deliveryPiasters,
  );

  /// Re-prices the applied code after the cart changed. A newer apply, a
  /// removal or a newer re-price wins, so a slow answer cannot overwrite it.
  Future<void> _repriceApplied() async {
    final applied = _appliedPromo;
    if (applied == null) return;
    final token = ++_promoToken;
    final price = await _pricePromo(applied.code);
    if (token != _promoToken || _disposed) return;
    if (price == null) {
      // the cart moved out of the code's reach: say so instead of showing a
      // discount the backend will refuse at place time
      _appliedPromo = null;
      _promoInvalid = true;
    } else {
      _appliedPromo = price;
    }
    _emit();
  }

  /// True while a code is being validated; the view shows the Apply
  /// button loading.
  bool get promoApplying => _promoApplying;

  /// True after the last entered code failed validation; the view
  /// shows the field error until the text changes or a code applies.
  bool get promoInvalid => _promoInvalid;

  /// Apply button callback. Empty input is ignored; a new code
  /// replaces the applied one.
  Future<void> applyPromo(String code) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty || _promoApplying) return;
    _promoApplying = true;
    _promoInvalid = false;
    _emit();
    final token = ++_promoToken;
    final promo = await _pricePromo(trimmed);
    if (token != _promoToken) return;
    _promoApplying = false;
    if (promo == null) {
      _promoInvalid = true;
    } else {
      _appliedPromo = promo;
      _promoInvalid = false;
    }
    _emit();
  }

  /// Typing after an invalid attempt clears the error.
  void promoTextChanged() {
    if (!_promoInvalid) return;
    _promoInvalid = false;
    _emit();
  }

  /// Remove button on the applied promo row.
  void removePromo() {
    if (_appliedPromo == null) return;
    _promoToken++;
    _appliedPromo = null;
    _promoInvalid = false;
    _emit();
  }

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

  /// True while the order is being placed; the view shows the Place
  /// order button loading.
  bool get placing => _placing;

  /// True while the cart re-reads the menu; Place order waits for it.
  bool get refreshing => _refresher.refreshing;

  /// True when the last refresh changed what the cart holds.
  bool get linesChanged => _refresher.linesChanged;

  /// Re-reads the live menu for every part: once when the cart opens, and again
  /// after a refusal that means the menu moved under the cart.
  Future<void> refreshParts({bool force = false}) =>
      _refresher.refresh(force: force);

  /// The just-placed order, or null before placement; the view swaps
  /// to the success state (the tracking screen is a later slice,
  /// tasks 5.12).
  ActiveOrderSummary? get placedOrder => _placedOrder;

  /// True when the last placement attempt failed; the view shows an
  /// inline error and the button stays usable (B23).
  bool get placementFailed => _placementFailed;

  /// The backend's own code when the last placement was refused, so the view
  /// can say what actually went wrong (`place_order:vendor_closed`, and so on)
  /// instead of one generic line. Null when nothing was refused.
  String? get placementFailureCode => _placementFailureCode;

  /// True when the order could not be placed because the customer has no
  /// delivery address yet: the view then offers the address screen instead of
  /// dead-ending on an error line.
  bool get needsAddress => _placementFailureCode == OrderFailure.noAddress;

  /// True when the order could not be placed because the profile is not ready:
  /// no stored address, or no users row / name and phone (0039). The view then
  /// opens the complete-profile gate instead of dead-ending on an error line.
  bool get needsProfile =>
      _placementFailureCode == OrderFailure.missingProfile ||
      (!pickup && _placementFailureCode == OrderFailure.noAddress);

  /// Place order button callback. Guards an empty cart, a second tap, a cart
  /// whose fee is still being priced, and placing twice. On success the cart
  /// clears and the promo and note reset (rules-v1 section 4; cash on delivery
  /// is the only v1 method). A failure surfaces placementFailed (B23).
  Future<void> placeOrder() async {
    // the menu is being re-read: the price on screen may not be the price the
    // server charges, so nothing is sent until the cart settles
    if (_placing ||
        _refresher.refreshing ||
        _quoteReader.reading ||
        isEmpty ||
        _placedOrder != null) {
      return;
    }
    _placing = true;
    _placementFailed = false;
    _placementFailureCode = null;
    // one key for this attempt, reused by every retry of it (0108)
    final checkoutKey = _checkoutKey ??= newCheckoutKey();
    _emit();
    try {
      final placed = await _ordersRepository.placeOrder(
        PlacedOrder(
          vendorCount: parts.length,
          itemCount: _cartRepository.cart.value.itemCount,
          totalPiasters: totalPiasters,
          parts: [
            for (final part in parts)
              PlacedOrderPart(
                vendorNameEn: part.vendor.nameEn,
                vendorNameAr: part.vendor.nameAr,
                itemCount: part.itemCount,
                totalPiasters: part.subtotalPiasters,
              ),
          ],
          note: _note,
          promoCode: _appliedPromo?.code,
          fulfilment: _fulfilment,
          lines: orderLinesFor(parts, _note),
          idempotencyKey: checkoutKey,
        ),
      );
      _placedOrder = placed;
      _checkoutKey = null;
      // a re-price still in flight must not resurrect the used code
      _promoToken++;
      _appliedPromo = null;
      _promoInvalid = false;
      _note = '';
      _refresher.clear();
      _cartRepository.clear();
    } on OrderFailure catch (failure) {
      _placementFailed = true;
      _placementFailureCode = failure.code;
      _refreshAfterFailure = checkoutFailureMovesMenu(failure.code);
      if (checkoutFailureClearsPromo(failure.code)) {
        // place_order rolled the order back, so the discount the cart still
        // shows is not real: drop it before the customer reads the total
        _promoToken++;
        _appliedPromo = null;
        // the field shows the code was rejected too, not only the line below
        _promoInvalid = true;
      }
    } catch (_) {
      _placementFailed = true;
    }
    _placing = false;
    _emit();
    if (_refreshAfterFailure) {
      _refreshAfterFailure = false;
      await refreshParts(force: true);
    }
  }
}
