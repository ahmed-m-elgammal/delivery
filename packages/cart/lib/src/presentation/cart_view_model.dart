import 'package:flutter/foundation.dart';

import 'package:catalog/catalog.dart';
import 'package:orders/orders.dart';
import 'package:promo/promo.dart';

import 'checkout_summary.dart';
import '../domain/checkout_policy.dart';
import 'cart_placer.dart';
import 'cart_promo.dart';
import 'cart_promo_repricing.dart';
import 'cart_quote_reader.dart';
import 'cart_refresher.dart';
import 'checkout_address_view_model.dart';
import 'checkout_failure_text.dart';
import 'placed_order_for.dart';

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
    AddressBook? addressBook,
    this.policy = CheckoutPolicy.unknown,
  }) {
    _cartRepository.parts.addListener(_onCartChanged);
    _placement = CheckoutPlacement(
      orders: _ordersRepository,
      onChanged: _emit,
      onPlaced: _orderPlaced,
      onRefused: _orderRefused,
    );
    _refresher = CartRefresher(
      cart: _cartRepository,
      catalog: catalog,
      onChanged: _emit,
      canRefresh: () => !isEmpty && _placement.placed == null,
    );
    _promo = CartPromo(repository: _promoRepository, onChanged: _emit);
    _address = CheckoutAddressViewModel(book: addressBook);
    _address.addListener(_onAddressChanged);
    _quoteReader = CartQuoteReader(
      source: quoteSource,
      onChanged: _emit,
      cart: _cartRepository,
      onPricesMoved: (_) => _refresher.noteLinesMoved(),
      // a fee the quote moved re-prices an applied code, which is priced
      // against the fee: the cart must show what place_order will charge
      onFeeMoved: _repricePromo,
    );
    _quoteReader.read(
      _cartRepository.parts.value,
      _fulfilment,
      addressId: _address.selected?.id,
    );
    _address.load();
  }

  final CartRepository _cartRepository;
  final PromoRepository _promoRepository;
  final OrdersRepository _ordersRepository;

  /// What the backend's settings say about checkout (the free-cancel window).
  /// [CheckoutPolicy.unknown] on a build that could not read them, and the
  /// screen then promises nothing it cannot keep.
  final CheckoutPolicy policy;

  /// The live-menu read behind [refreshParts].
  late final CartRefresher _refresher;

  /// The fee the server will charge (0079).
  late final CartQuoteReader _quoteReader;

  /// The code applied to the cart, priced by the backend.
  late final CartPromo _promo;

  /// Placing the order, and what the server said about it.
  late final CheckoutPlacement _placement;

  /// Which address this order goes to, chosen at checkout.
  late final CheckoutAddressViewModel _address;

  bool _disposed = false;
  String _note = '';

  /// One key per checkout attempt (0108); see [CheckoutKey].
  final _checkoutKey = CheckoutKey();
  Fulfilment _fulfilment = Fulfilment.delivery;

  @override
  void dispose() {
    _disposed = true;
    _cartRepository.parts.removeListener(_onCartChanged);
    _address.removeListener(_onAddressChanged);
    _address.dispose();
    super.dispose();
  }

  void _emit() {
    // cart mutations can land after the view is gone (back pressed)
    if (!_disposed) notifyListeners();
  }

  /// A cart change moves the totals, so an applied code has to be priced
  /// again by the backend: the customer must see what they will pay.
  void _onCartChanged() {
    // a changed cart is a different checkout, so a retry is not answered with
    // an order for the cart as it was before
    _checkoutKey.reset();
    // pickup collects from one branch: a cart that grew a second vendor can no
    // longer be collected, so the screen falls back to delivery instead of
    // sending an order the backend will refuse
    if (!pickupAvailable) _fulfilment = Fulfilment.delivery;
    _emit();
    _readQuote();
    _repricePromo();
  }

  /// Prices the fee for the address this order goes to, never the default one
  /// behind the customer's back.
  void _readQuote() =>
      _quoteReader.read(parts, _fulfilment, addressId: _address.selected?.id);

  /// Re-prices the applied code after the fee, the cart or the address moved.
  void _repricePromo() {
    final fee = quote?.deliveryFeePiasters;
    if (fee == null) return;
    repriceAppliedPromo(_promo, parts: parts, deliveryFeePiasters: fee);
  }

  /// The address the order goes to moved: the fee is priced for a different
  /// place and the code is priced against that fee, so both are read again.
  void _onAddressChanged() {
    _emit();
    _readQuote();
    _repricePromo();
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
    _readQuote();
    // the fee the backend prices a code against changed with the choice
    _repricePromo();
  }

  /// Live vendor parts (schema-v1: one part per vendor; single-vendor
  /// by default, multi-vendor behind the feature flag, tasks 1.10).
  List<CartVendorPart> get parts => _cartRepository.parts.value;

  /// True when nothing is in the cart (view shows the empty state, Ali 52390653).
  bool get isEmpty => parts.isEmpty;

  /// The server's answer for this cart (0167), or null before one lands.
  CartQuote? get quote => _quoteReader.quote;

  /// True while the order is being priced.
  bool get quoteReading => _quoteReader.reading;

  /// True when the last price read failed; Place order then stays disabled.
  bool get quoteFailed => _quoteReader.failed;

  /// Reads the price again, after a failure.
  void retryQuote() => _readQuote();

  /// The numbers and lines the summary draws, from the quote and the settings.
  CheckoutSummary get summary => CheckoutSummary(
    parts: parts,
    quote: quote,
    discountPiasters: _promo.applied?.discountTotalPiasters ?? 0,
    policy: policy,
  );

  /// The applied promo and what the backend says it is worth, or null
  /// (tasks 5.9/5.10 promo apply flow).
  PromoPrice? get appliedPromo => _promo.applied;

  /// True while a code is being validated; the view shows the Apply button loading.
  bool get promoApplying => _promo.applying;

  /// True after the last entered code failed validation; the view
  /// shows the field error until the text changes or a code applies.
  bool get promoInvalid => _promo.invalid;

  /// Apply button callback. Empty input is ignored; a new code replaces the applied one.
  Future<void> applyPromo(String code) {
    final fee = quote?.deliveryFeePiasters;
    if (fee == null) return Future<void>.value();
    return _promo.apply(
      code,
      lines: promoLinesFor(parts),
      deliveryFeePiasters: fee,
    );
  }

  /// Typing after an invalid attempt clears the error.
  void promoTextChanged() => _promo.textChanged();

  /// Remove button on the applied promo row.
  void removePromo() => _promo.remove();

  /// The addresses the customer could send this order to, the default first.
  List<CustomerAddress> get addresses => _address.addresses;

  /// The address this order goes to, or null when the customer has none saved.
  CustomerAddress? get selectedAddress => _address.selected;

  /// True while the saved addresses are being read.
  bool get addressesLoading => _address.loading;

  /// True when the saved addresses could not be read.
  bool get addressesFailed => _address.failed;

  /// True when the customer can change the address here, which needs a backend
  /// to read the list from.
  bool get canPickAddress => _address.canPick;

  /// Picks the address this order goes to. The fee and an applied code are
  /// priced again for it, and the order is placed against it.
  void selectAddress(String id) => _address.select(id);

  /// An address saved at checkout becomes the one this order goes to.
  void addressSaved(CustomerAddress saved) => _address.adopt(saved);

  /// The order-level "Special request" note (Ali, 3 Dec; per-item
  /// notes deferred). Lives in the view model until the checkout backend lands.
  String get note => _note;

  /// Special request field callback.
  void setNote(String note) {
    if (note == _note) return;
    _note = note;
    _emit();
  }

  /// Quantity stepper callback; 0 removes the line (parent-approved
  /// deviation from the static wireframe rows, tasks 1.10 requires quantity editing).
  void setQuantity(String vendorId, String productId, int quantity) {
    _cartRepository.setQuantity(vendorId, productId, quantity);
  }

  /// True while the cart re-reads the menu; Place order waits for it.
  bool get refreshing => _refresher.refreshing;

  /// True when the last refresh changed what the cart holds.
  bool get linesChanged => _refresher.linesChanged;

  /// Re-reads the live menu for every part: once when the cart opens, and again
  /// after a refusal that means the menu moved under the cart.
  Future<void> refreshParts({bool force = false}) =>
      _refresher.refresh(force: force);

  /// True while the order is being placed; the view shows the Place order button loading.
  bool get placing => _placement.placing;

  /// The just-placed order, or null before placement; the view swaps
  /// to the success state (the tracking screen is a later slice, tasks 5.12).
  ActiveOrderSummary? get placedOrder => _placement.placed;

  /// True when the last placement attempt failed; the view shows an
  /// inline error and the button stays usable (B23).
  bool get placementFailed => _placement.failed;

  /// The backend's own code when the last placement was refused, so the view
  /// can say what actually went wrong instead of one generic line.
  String? get placementFailureCode => _placement.failureCode;

  /// True when the order could not be placed because the customer has no
  /// delivery address yet: the view then offers the address screen instead of
  /// dead-ending on an error line.
  bool get needsAddress => _placement.needsAddress;

  /// True when the order could not be placed because the profile is not ready
  /// (0039): the view opens the complete-profile gate instead.
  bool get needsProfile => !pickup && _placement.needsProfile;

  /// The order went through: the cart is spent and the note and code go with it.
  void _orderPlaced() {
    // a re-price still in flight must not resurrect the used code
    _promo.clear();
    _note = '';
    _refresher.clear();
    _cartRepository.clear();
  }

  /// The server refused: an order that was rolled back takes its discount with
  /// it, and a refusal that means the menu moved re-reads the live menu.
  void _orderRefused(String code) {
    if (checkoutFailureClearsPromo(code)) {
      // place_order rolled the order back, so the discount the cart still
      // shows is not real: drop it before the customer reads the total
      _promo.reject();
    }
  }

  /// Place order button callback. Guards an empty cart, a second tap, a cart
  /// whose fee is still being priced, and placing twice. On success the cart
  /// clears (rules-v1 section 4; cash on delivery is the only v1 method). A
  /// failure surfaces placementFailed (B23).
  Future<void> placeOrder() async {
    // the menu is being re-read: the price on screen may not be the price the
    // server charges, so nothing is sent until the cart settles
    final total = summary.totalPiasters;
    if (placing ||
        _refresher.refreshing ||
        _quoteReader.reading ||
        isEmpty ||
        total == null) {
      return;
    }
    await _placement.place(
      placedOrderFor(
        parts: parts,
        itemCount: _cartRepository.cart.value.itemCount,
        totalPiasters: total,
        note: _note,
        promoCode: _promo.applied?.code,
        fulfilment: _fulfilment,
        idempotencyKey: _checkoutKey.current,
        addressId: _address.selected?.id,
      ),
    );
    if (checkoutFailureMovesMenu(_placement.failureCode)) {
      await refreshParts(force: true);
    }
  }
}
