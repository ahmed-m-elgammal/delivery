import 'package:flutter/foundation.dart';

import 'package:catalog/catalog.dart';
import 'package:orders/orders.dart';
import 'package:promo/promo.dart';

import 'checkout_note.dart';
import 'checkout_schedule.dart';
import 'checkout_scheduling.dart';
import 'checkout_summary.dart';
import '../domain/pickup_rules.dart';
import 'cart_clear.dart';
import 'cart_placer.dart';
import 'cart_promo.dart';
import 'cart_promo_flow.dart';
import 'cart_quote_reader.dart';
import 'cart_refresher.dart';
import 'checkout_address_view_model.dart';
import 'checkout_failure_text.dart';
import 'placed_order_for.dart';

/// Cart screen state: the view renders this and forwards events; no business
/// logic or navigation lives in the view. Money is integer piasters throughout.
class CartViewModel extends ChangeNotifier {
  CartViewModel({
    required this._cartRepository,
    required this._promoRepository,
    required this._ordersRepository,
    CatalogRepository? catalog,
    CartQuoteSource? quoteSource,
    AddressBook? addressBook,
    ScheduleSlotSource? scheduleSource,
    DateTime Function()? clock,
  }) {
    _promo = CartPromo(repository: _promoRepository, onChanged: _emit);
    _promoFlow = CartPromoFlow(
      promo: _promo,
      parts: () => parts,
      deliveryFee: () => quote?.deliveryFeePiasters,
    );
    _scheduling = CheckoutScheduling(
      source: scheduleSource,
      onChanged: _emit,
      clock: clock ?? DateTime.now,
      // the chosen time is kept with the cart, so a restart cannot lose it
      cart: _cartRepository,
    );
    _cartRepository.parts.addListener(_onCartChanged);
    _cartRepository.storeFailure.addListener(_emit);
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
    _clear = CartClear(
      cart: _cartRepository,
      promo: _promo,
      note: _note,
      scheduling: _scheduling,
      refresher: _refresher,
      placement: _placement,
    );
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

  late final CartRefresher _refresher;

  /// The fee the server will charge (0079).
  late final CartQuoteReader _quoteReader;

  /// The code applied to the cart, priced by the backend.
  late final CartPromo _promo;

  /// Emptying the cart, and whether the device took the empty one.
  late final CartClear _clear;

  /// The code side: pricing, and the code that waits for a quote.
  late final CartPromoFlow _promoFlow;

  /// The times this bag can be ordered for (0354), the one chosen (0352), and
  /// the single clock both are judged by.
  late final CheckoutScheduling _scheduling;

  /// Asks the server which times this bag can be ordered for, when the picker
  /// opens, so a list drawn an hour ago is not drawn again.
  Future<void> loadScheduleSlots() => _scheduling.load(parts);

  /// Placing the order, and what the server said about it.
  late final CheckoutPlacement _placement;

  /// Which address this order goes to, chosen at checkout.
  late final CheckoutAddressViewModel _address;

  bool _disposed = false;

  /// The special request as the customer types it; the order carries it.
  final _note = CheckoutNote();

  /// The address the quote in hand was priced for; the address book's loading
  String? _quotedAddressId;

  /// One key per checkout attempt (0108); see [CheckoutKey].
  final _checkoutKey = CheckoutKey();
  Fulfilment _fulfilment = Fulfilment.delivery;

  @override
  void dispose() {
    _disposed = true;
    _cartRepository.parts.removeListener(_onCartChanged);
    _cartRepository.storeFailure.removeListener(_emit);
    _address.removeListener(_onAddressChanged);
    _note.removeListener(_emit);
    _address.dispose();
    _scheduling.dispose();
    super.dispose();
  }

  void _emit() {
    // cart mutations can land after the view is gone (back pressed)
    if (_disposed) return;
    _promoFlow.onQuote();
    notifyListeners();
  }

  /// A cart change moves the totals, so an applied code has to be priced
  void _onCartChanged() {
    // a changed cart is a different checkout, so a retry must not be answered
    // with an order for the cart as it was before
    _checkoutKey.reset();
    // pickup collects from one branch: a cart that grew a second vendor falls
    // back to delivery rather than sending an order the backend will refuse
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

  void _repricePromo() => _promoFlow.reprice();

  /// The address moved. Only a pick that actually changed counts: the book also
  /// emits when it starts and finishes reading, and re-pricing for those threw
  /// away the quote the customer was looking at.
  void _onAddressChanged() {
    _emit();
    if (_address.selected?.id == _quotedAddressId) return;
    _readQuote();
    _repricePromo();
  }

  /// The chosen time, and the times the server offers for this bag (0354).
  CheckoutSchedule get schedule => _scheduling.schedule;
  DateTime? get scheduledFor => _scheduling.slot;

  void setScheduledFor(DateTime? slot) => _scheduling.setSlot(slot);

  /// Delivered to the address, or collected from the branch (0045).
  Fulfilment get fulfilment => _fulfilment;

  bool get pickup => _fulfilment == Fulfilment.pickup;

  /// Pickup collects from one branch (0045); a home kitchen offers none.
  bool get pickupAvailable => pickupAvailableFor(parts);

  /// Delivery or pickup; an unavailable pickup is ignored.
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

  bool get quoteFailed => _quoteReader.failed;

  void retryQuote() => _readQuote();

  CheckoutSummary get summary => CheckoutSummary(
    parts: parts,
    quote: quote,
    discountPiasters: _promo.applied?.discountTotalPiasters ?? 0,
  );

  PromoPrice? get appliedPromo => _promoFlow.applied;

  bool get promoApplying => _promoFlow.applying;

  bool get promoInvalid => _promoFlow.invalid;

  /// Apply: empty input is ignored, a new code replaces the applied one.
  Future<void> applyPromo(String code) => _promoFlow.apply(code);

  void promoTextChanged() => _promoFlow.textChanged();

  void removePromo() => _promoFlow.remove();

  List<CustomerAddress> get addresses => _address.addresses;

  /// The address this order goes to, or null when the customer has none saved.
  CustomerAddress? get selectedAddress => _address.selected;

  bool get addressesFailed => _address.failed;

  bool get canPickAddress => _address.canPick;

  /// Picks the address: the fee and the code are priced again for it.
  void selectAddress(String id) => _address.select(id);

  /// An address saved at checkout becomes the one this order goes to.
  void addressSaved(CustomerAddress saved) => _address.adopt(saved);

  void retryAddresses() => _address.load();

  /// The order-level special request, sent as place_order's p_note (0232).
  String get note => _note.note;

  void setNote(String note) => _note.set(note);

  /// Quantity stepper; 0 removes the line (tasks 1.10 needs editing).
  void setQuantity(String vendorId, String productId, int quantity) {
    _cartRepository.setQuantity(vendorId, productId, quantity);
  }

  bool get refreshing => _refresher.refreshing;

  bool get linesChanged => _refresher.linesChanged;

  /// Re-reads the live menu: on open, and after a refusal that moved it.
  Future<void> refreshParts({bool force = false}) =>
      _refresher.refresh(force: force);

  bool get placing => _placement.placing;

  ActiveOrderSummary? get placedOrder => _placement.placed;

  /// The total checkout showed when the order was sent.
  int? get placedQuotedTotalPiasters => _placement.placedQuotedTotal;

  /// True when the last placement attempt failed; the view shows an
  bool get placementFailed => _placement.failed;

  /// The backend's own refusal code, so the view says what went wrong.
  String? get placementFailureCode => _placement.failureCode;

  /// The customer has no delivery address yet: the view offers the address screen.
  bool get needsAddress => _placement.needsAddress;

  bool get needsProfile => !pickup && _placement.needsProfile;

  /// Empty the cart on the customer's word: lines, code, note, time, device copy.
  void clearCart() {
    // not while place_order is on the wire: an emptied cart resets the key
    // that protects a retry, and the order may already exist on the server.
    // The buttons are disabled for the same reason.
    if (_placement.placing) return;
    // a code waiting for a price must not outlive the cart it arrived for
    _promoFlow.dropPending();
    _clear.clear();
  }

  bool get storeWriteFailed => _clear.storeWriteFailed;

  void retryStoreWrite() => _clear.retryStoreWrite();

  /// The order went through: the cart is spent and the note and code go with it.
  void _orderPlaced() {
    // a re-price still in flight must not resurrect the used code, and a code
    // still waiting for a price must not land on the next cart
    _promoFlow.dropPending();
    _clear.clear();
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
      scheduledFor: _scheduling.slot,
    ),
    empty: isEmpty,
    refreshing: _refresher.refreshing,
    readingQuote: _quoteReader.reading,
    total: summary.totalPiasters,
    onMenuMoved: () => refreshParts(force: true),
    movesMenu: checkoutFailureMovesMenu,
  );
}
