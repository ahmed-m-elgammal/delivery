import 'package:flutter/foundation.dart';

import 'package:catalog/catalog.dart';
import 'package:orders/orders.dart';
import 'package:promo/promo.dart';

import 'checkout_choices.dart';
import 'checkout_schedule.dart';
import 'checkout_summary.dart';
import '../domain/pickup_rules.dart';
import 'cart_clear.dart';
import 'cart_placer.dart';
import 'cart_pricing.dart';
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
    _choices = CheckoutChoices(
      promoRepository: _promoRepository,
      cart: _cartRepository,
      scheduleSource: scheduleSource,
      clock: clock ?? DateTime.now,
      parts: () => parts,
      deliveryFee: () => quote?.deliveryFeePiasters,
      onChanged: _emit,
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
      promo: _choices.promo,
      note: _choices.note,
      scheduling: _choices.scheduling,
      refresher: _refresher,
      placement: _placement,
    );
    _address = CheckoutAddressViewModel(book: addressBook);
    _address.addListener(_onAddressChanged);
    _choices.note.addListener(_emit);
    _pricing = CartPricing(
      source: quoteSource,
      cart: _cartRepository,
      parts: () => parts,
      fulfilment: () => _fulfilment,
      addressId: () => _address.selected?.id,
      onChanged: _emit,
      onPricesMoved: (_) => _refresher.noteLinesMoved(),
      // a fee the quote moved re-prices an applied code, which is priced
      // against the fee: the cart must show what place_order will charge
      onFeeMoved: _repricePromo,
      discount: () => _choices.discount,
    );
    _pricing.read();
    _address.load();
  }

  final CartRepository _cartRepository;
  final PromoRepository _promoRepository;
  final OrdersRepository _ordersRepository;

  late final CartRefresher _refresher;

  /// The fee the server will charge (0079), and when it is taken again.
  late final CartPricing _pricing;

  /// The code, the words and the time: what travels with the order.
  late final CheckoutChoices _choices;

  /// Emptying the cart, and whether the device took the empty one.
  late final CartClear _clear;

  /// Asks the server which times this bag can be ordered for, when the picker
  /// opens, so a list drawn an hour ago is not drawn again.
  Future<void> loadScheduleSlots() => _choices.loadSlots(parts);

  /// Placing the order, and what the server said about it.
  late final CheckoutPlacement _placement;

  /// Which address this order goes to, chosen at checkout.
  late final CheckoutAddressViewModel _address;

  bool _disposed = false;

  /// True from the tap until the order is placed.
  bool _tapInFlight = false;

  /// One key per checkout attempt (0108); see [CheckoutKey].
  final _checkoutKey = CheckoutKey();
  Fulfilment _fulfilment = Fulfilment.delivery;

  @override
  void dispose() {
    _disposed = true;
    _cartRepository.parts.removeListener(_onCartChanged);
    _cartRepository.storeFailure.removeListener(_emit);
    _address.removeListener(_onAddressChanged);
    _choices.note.removeListener(_emit);
    _address.dispose();
    _choices.dispose();
    super.dispose();
  }

  void _emit() {
    // cart mutations can land after the view is gone (back pressed)
    if (_disposed) return;
    _choices.onQuote();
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
    _pricing.read();
    _repricePromo();
  }

  void _repricePromo() => _choices.reprice();

  /// Only a pick that changed counts: the book also emits as it reads.
  void _onAddressChanged() {
    _emit();
    _pricing.readForAddress();
    _repricePromo();
  }

  /// The chosen time, and the times the server offers for this bag (0354).
  CheckoutSchedule get schedule => _choices.schedule;
  DateTime? get scheduledFor => _choices.slot;

  void setScheduledFor(DateTime? slot) => _choices.setSlot(slot);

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
    _pricing.read();
    // the fee the backend prices a code against changed with the choice
    _repricePromo();
  }

  /// Live vendor parts (schema-v1: one part per vendor).
  List<CartVendorPart> get parts => _cartRepository.parts.value;

  bool get isEmpty => parts.isEmpty;

  CartQuote? get quote => _pricing.quote;

  bool get quoteReading => _pricing.reading;

  bool get quoteFailed => _pricing.failed;

  bool get totalMoved => _pricing.moved || _placement.totalMoved;

  void retryQuote() => _pricing.retry();

  /// Prices the cart again when the screen comes back from the background.
  void refreshQuote() {
    if (isEmpty || _placement.placed != null) return;
    _pricing.refresh();
  }

  CheckoutSummary get summary =>
      CheckoutSummary.of(parts: parts, quote: quote, discount: _choices.discount);

  PromoPrice? get appliedPromo => _choices.promoFlow.applied;

  bool get promoApplying => _choices.promoFlow.applying;

  bool get promoInvalid => _choices.promoFlow.invalid;

  /// Apply: empty input is ignored, a new code replaces the applied one.
  Future<void> applyPromo(String code) => _choices.promoFlow.apply(code);

  void promoTextChanged() => _choices.promoFlow.textChanged();

  void removePromo() => _choices.promoFlow.remove();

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

  /// The order-level special request, sent as place_order's p_choices.note (0232).
  String get note => _choices.note.note;

  void setNote(String note) => _choices.note.set(note);

  /// Quantity stepper; 0 removes the line (tasks 1.10 needs editing).
  void setQuantity(String vendorId, String productId, int quantity) {
    _cartRepository.setQuantity(vendorId, productId, quantity);
  }

  bool get refreshing => _refresher.refreshing;

  bool get linesChanged => _refresher.linesChanged;

  Future<void> refreshParts({bool force = false}) =>
      _refresher.refresh(force: force);

  bool get placing => _tapInFlight || _placement.placing;

  ActiveOrderSummary? get placedOrder => _placement.placed;

  /// The total checkout showed when the order was sent.
  int? get placedQuotedTotalPiasters => _placement.placedQuotedTotal;

  bool get placementFailed => _placement.failed;

  /// The backend's refusal code, and the total it carried when it moved (0366).
  String? get placementFailureCode => _placement.failureCode;

  int? get serverTotalPiasters => _placement.serverTotalPiasters;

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
    _choices.promoFlow.dropPending();
    _clear.clear();
  }

  bool get storeWriteFailed => _clear.storeWriteFailed;

  void retryStoreWrite() => _clear.retryStoreWrite();

  /// The order went through: the cart is spent and the note and code go with it.
  void _orderPlaced() {
    // a re-price still in flight must not resurrect the used code, and a code
    // still waiting for a price must not land on the next cart
    _choices.promoFlow.dropPending();
    _clear.clear();
  }

  /// The server refused: an order that was rolled back takes its discount with
  /// it, and a refusal that means the menu moved re-reads the live menu.
  void _orderRefused(String code) {
    // the total moved between the quote and the charge: price the cart again so
    // the button and the summary show the number the server named (0366)
    if (code == OrderFailure.totalMoved) _pricing.read();
    if (checkoutFailureClearsPromo(code)) {
      // place_order rolled the order back, so the discount the cart still
      // shows is not real: drop it before the customer reads the total
      _choices.promo.reject();
    }
  }

  /// Place order button callback: the guards and the placement itself live in
  /// [CheckoutPlacement.checkout], so this only hands over what to send.
  ///
  /// The quote in hand was taken when the cart last changed, and a price or a
  /// fee can move while the cart sits open. So the tap prices the cart once more
  /// first (0366): a total that moved is shown to the customer and the order is
  /// not sent, and the server refuses the same way if it moves again in the
  /// instant between that read and the charge.
  Future<void> placeOrder() async {
    if (_tapInFlight) return;
    _tapInFlight = true;
    try {
      await _placement.checkout(
        // the tap prices the cart once more before it sends (0366)
        requote: _pricing.readAtTap,
        order: _orderFor,
        empty: isEmpty,
        refreshing: _refresher.refreshing,
        readingQuote: _pricing.reading,
        total: summary.totalPiasters,
        onMenuMoved: () => refreshParts(force: true),
        movesMenu: checkoutFailureMovesMenu,
      );
    } finally {
      _tapInFlight = false;
      _emit();
    }
  }

  /// The order this cart hands the repository for one attempt.
  PlacedOrder _orderFor(int totalPiasters) => placedOrderFor(
    parts: parts,
    itemCount: _cartRepository.cart.value.itemCount,
    totalPiasters: totalPiasters,
    note: _choices.note.note,
    promoCode: _choices.promo.applied?.code,
    fulfilment: _fulfilment,
    idempotencyKey: _checkoutKey.current,
    addressId: _address.selected?.id,
    scheduledFor: _choices.scheduling.slot,
  );
}
