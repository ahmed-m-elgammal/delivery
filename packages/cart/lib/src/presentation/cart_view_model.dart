import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:catalog/catalog.dart';
import 'package:orders/orders.dart';
import 'package:promo/promo.dart';

import 'checkout_note.dart';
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

/// Cart screen state: the view renders this and forwards events; no business
/// logic or navigation lives in the view. All money is integer piasters (the
/// repo money rule); the view formats with AppNumberFormat.egpFromPiasters,
/// never ad hoc.
class CartViewModel extends ChangeNotifier {
  CartViewModel({
    required this._cartRepository,
    required this._promoRepository,
    required this._ordersRepository,
    CatalogRepository? catalog,
    CartQuoteSource? quoteSource,
    AddressBook? addressBook,
    this.policy = CheckoutPolicy.unknown,
    BalanceOrderPlacement? balance,
    Future<int?> Function()? readBalance,
  }) {
    _cartRepository.parts.addListener(_onCartChanged);
    _placement = CheckoutPlacement(
      orders: _ordersRepository,
      onChanged: _emit,
      onPlaced: _orderPlaced,
      onRefused: _orderRefused,
      balance: balance,
      useBalance: false,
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
    _note.addListener(_emit);
    _quoteReader = CartQuoteReader(
      source: quoteSource,
      onChanged: _emit,
      cart: _cartRepository,
      onPricesMoved: (_) => _refresher.noteLinesMoved(),
      // a fee the quote moved re-prices an applied code, which is priced
      // against the fee: the cart must show what place_order will charge
      onFeeMoved: _repricePromo,
    );
    _readBalance = readBalance;
    unawaited(_loadBalance());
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

  /// The special request as the customer types it; the order carries it.
  final _note = CheckoutNote();

  /// A code that arrived before the cart had a price (a promo picked on the
  String? _pendingPromoCode;

  /// The address the quote in hand was priced for; the address book's loading
  String? _quotedAddressId;

  /// One key per checkout attempt (0108); see [CheckoutKey].
  final _checkoutKey = CheckoutKey();
  Fulfilment _fulfilment = Fulfilment.delivery;

  @override
  void dispose() {
    _disposed = true;
    _cartRepository.parts.removeListener(_onCartChanged);
    _address.removeListener(_onAddressChanged);
    _note.removeListener(_emit);
    _address.dispose();
    super.dispose();
  }

  void _emit() {
    // cart mutations can land after the view is gone (back pressed)
    if (_disposed) return;
    _applyPendingPromo();
    notifyListeners();
  }

  /// A code is priced against the delivery fee, so a code that arrived before
  void _applyPendingPromo() {
    final code = _pendingPromoCode;
    if (code == null || quote?.deliveryFeePiasters == null) return;
    _pendingPromoCode = null;
    applyPromo(code);
  }

  /// A cart change moves the totals, so an applied code has to be priced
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
  void _readQuote() {
    _quotedAddressId = _address.selected?.id;
    _quoteReader.read(parts, _fulfilment, addressId: _quotedAddressId);
  }

  /// Re-prices the applied code after the fee, the cart or the address moved.
  void _repricePromo() {
    final fee = quote?.deliveryFeePiasters;
    if (fee == null) return;
    repriceAppliedPromo(_promo, parts: parts, deliveryFeePiasters: fee);
  }

  /// The address the order goes to moved: the fee is priced for a different
  /// Only a pick that actually changed counts: the book also emits when it
  /// starts and finishes reading, and re-pricing for those threw away the
  /// quote the customer was looking at, three times over on open.
  void _onAddressChanged() {
    _emit();
    if (_address.selected?.id == _quotedAddressId) return;
    _readQuote();
    _repricePromo();
  }

  /// Delivered to the address, or collected from the branch (0045).
  Fulfilment get fulfilment => _fulfilment;

  bool get pickup => _fulfilment == Fulfilment.pickup;

  /// Pickup collects from one branch (0045) that has a branch to collect from.
  bool get pickupAvailable =>
      parts.length <= 1 && (parts.isEmpty || parts.first.vendor.hasBranch);

  /// Delivery or pickup choice callback. An unavailable pickup is ignored, so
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
  List<CartVendorPart> get parts => _cartRepository.parts.value;

  /// Nothing in the cart: the view shows the empty state (Ali 52390653).
  bool get isEmpty => parts.isEmpty;

  /// The server's answer for this cart (0167), or null before one lands.
  CartQuote? get quote => _quoteReader.quote;

  bool get quoteReading => _quoteReader.reading;

  /// The last price read failed; Place order stays disabled.
  bool get quoteFailed => _quoteReader.failed;

  void retryQuote() => _readQuote();

  /// The numbers and lines the summary draws, from the quote and the settings.
  CheckoutSummary get summary => CheckoutSummary(
    parts: parts,
    quote: quote,
    discountPiasters: _promo.applied?.discountTotalPiasters ?? 0,
    policy: policy,
  );

  /// The applied promo and what the backend says it is worth
  PromoPrice? get appliedPromo => _promo.applied;

  /// A code is being validated; the Apply button shows loading.
  bool get promoApplying => _promo.applying;

  /// The last entered code failed validation; the view
  bool get promoInvalid => _promo.invalid;

  /// Apply: empty input is ignored, a new code replaces the applied one.
  Future<void> applyPromo(String code) {
    final fee = quote?.deliveryFeePiasters;
    if (fee == null) {
      final trimmed = code.trim();
      _pendingPromoCode = trimmed.isEmpty ? null : trimmed;
      return Future<void>.value();
    }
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

  /// The addresses this order could go to, the default first.
  List<CustomerAddress> get addresses => _address.addresses;

  /// The address this order goes to, or null when the customer has none saved.
  CustomerAddress? get selectedAddress => _address.selected;

  bool get addressesLoading => _address.loading;

  bool get addressesFailed => _address.failed;

  /// A backend to read the address list from, so the picker can open.
  bool get canPickAddress => _address.canPick;

  /// Picks the address: the fee and the code are priced again for it.
  void selectAddress(String id) => _address.select(id);

  /// An address saved at checkout becomes the one this order goes to.
  void addressSaved(CustomerAddress saved) => _address.adopt(saved);

  /// The order-level special request, sent as place_order's p_note (0232).
  String get note => _note.note;

  void setNote(String note) => _note.set(note);

  /// Quantity stepper; 0 removes the line (tasks 1.10 needs editing).
  void setQuantity(String vendorId, String productId, int quantity) {
    _cartRepository.setQuantity(vendorId, productId, quantity);
  }

  /// The cart is re-reading the live menu; Place order waits.
  bool get refreshing => _refresher.refreshing;

  bool get linesChanged => _refresher.linesChanged;

  /// Re-reads the live menu: on open, and after a refusal that moved it.
  Future<void> refreshParts({bool force = false}) =>
      _refresher.refresh(force: force);

  /// The order is being placed; the button shows loading.
  bool get placing => _placement.placing;

  /// The just-placed order, or null before placement.
  ActiveOrderSummary? get placedOrder => _placement.placed;

  /// The total checkout showed when the order was sent; the success state
  /// names it when the server's own total differs.
  int? get placedQuotedTotalPiasters => _placement.placedQuotedTotal;

  /// True when the last placement attempt failed; the view shows an
  bool get placementFailed => _placement.failed;

  /// The backend's own refusal code, so the view says what went wrong.
  String? get placementFailureCode => _placement.failureCode;

  /// True when the order could not be placed because the customer has no
  /// delivery address yet: the view then offers the address screen instead of
  bool get needsAddress => _placement.needsAddress;

  /// The profile is not ready: the view offers the profile gate.
  bool get needsProfile => !pickup && _placement.needsProfile;

  /// The order went through: the cart is spent and the note and code go with it.
  void _orderPlaced() {
    // a re-price still in flight must not resurrect the used code
    _promo.clear();
    _note.clear();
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

  bool _useBalance = false;
  final ValueNotifier<int?> _balance = ValueNotifier<int?>(null);

  /// What the customer's balance holds, when this build can read it. Null means
  /// the checkout does not offer the balance at all, or that the read has not
  /// come back: an option drawn before its number is known would be a guess.
  int? get balancePiasters => _balance.value;

  /// True when he picked his balance as the way to pay this order.
  bool get useBalance => _useBalance;

  Future<int?> Function()? _readBalance;

  Future<void> _loadBalance() async {
    final read = _readBalance;
    if (read == null) return;
    try {
      final value = await read();
      if (_disposed) return;
      _balance.value = value;
      _emit();
    } on Object {
      // a balance we could not read is a method we do not offer; the customer
      // still has cash, so this is not worth an error line
    }
  }

  /// The balance can pay this order only when it covers the total the checkout
  /// is showing: offering it for less would be offering a refusal.
  bool get balanceCoversTotal {
    final balance = balancePiasters;
    final total = summary.totalPiasters;
    return balance != null && balance > 0 && total != null && balance >= total;
  }

  /// Picks the way to pay. Choosing the balance when it does not cover the
  /// order is ignored rather than remembered: the button must never send an
  /// order the server will refuse.
  void setUseBalance(bool value) {
    final next = value && balanceCoversTotal;
    if (_useBalance == next) return;
    _useBalance = next;
    _placement.useBalance = next;
    _emit();
  }

  /// Place order button callback: the guards and the placement itself live in
  /// [CheckoutPlacement.checkout], so this only hands over what to send.
  Future<void> placeOrder() => _placement.checkout(
    order: (totalPiasters) => placedOrderFor(
      parts: parts,
      itemCount: _cartRepository.cart.value.itemCount,
      totalPiasters: totalPiasters,
      note: _note.note,
      promoCode: _promo.applied?.code,
      fulfilment: _fulfilment,
      idempotencyKey: _checkoutKey.current,
      addressId: _address.selected?.id,
    ),
    empty: isEmpty,
    refreshing: _refresher.refreshing,
    readingQuote: _quoteReader.reading,
    total: summary.totalPiasters,
    onMenuMoved: () => refreshParts(force: true),
    movesMenu: checkoutFailureMovesMenu,
  );
}
