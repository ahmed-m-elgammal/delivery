import 'package:catalog/catalog.dart';
import 'package:flutter/foundation.dart';
import 'package:orders/orders.dart';

/// The cart's read of the order the server would charge (0079, 0167), kept out
/// of the view model so the view model stays about the order.
///
/// Every number the summary shows comes from this one call: the items total, the
/// delivery fee, the total and each line's price. There is no fallback. A quote
/// that has not answered, or that failed, leaves the cart with no total, and
/// checkout says so and keeps Place order disabled until it has one: a refused
/// cart must never show a number the customer would not be charged.
class CartQuoteReader {
  CartQuoteReader({
    required this.source,
    required this.onChanged,
    this.cart,
    this.onPricesMoved,
    this.onFeeMoved,
    this.hasAnotherAddress = _noneSaved,
    this.onAddressGone,
  });

  /// Told when the server says the address this order named is gone, so the
  /// cart can read the book again: the customer is about to be sent to a
  /// picker, and a picker built from a stale list offers a choice that is not
  /// there.
  final VoidCallback? onAddressGone;

  /// Whether the customer has an address besides the one the read named. A
  /// `no_address` answer with a name is only "the address went away, pick
  /// another" when there is another one to pick; for a customer whose only
  /// address is gone, it is "you need an address" like any other.
  final bool Function() hasAnotherAddress;

  static bool _noneSaved() => false;

  /// Who prices the order; null on a build without a backend, which therefore
  /// cannot price an order and cannot place one either.
  final CartQuoteSource? source;

  /// Told when the state moved, so the screen redraws.
  final VoidCallback onChanged;

  /// The cart the quote's per-line prices are written to; null leaves the cart
  /// alone and only the order-level numbers are read.
  final CartRepository? cart;

  /// Told when a line's price moved or a line was dropped, so the cart says so
  /// the way it already does for a menu price change.
  final void Function(CartRefresh refresh)? onPricesMoved;

  /// Told when a new quote moved the delivery fee on a cart that did not move,
  /// so an applied code can be priced again against the new fee. A code is
  /// priced against the fee (0144 `price_promo` takes it), so a fee the cart
  /// did not re-price would leave the total on screen disagreeing with the one
  /// place_order charges.
  final void Function()? onFeeMoved;

  bool _reading = false;
  bool _failed = false;
  String? _failureCode;
  CartQuote? _quote;

  /// The fee the last quote answered, to tell a fee that moved from one that
  /// did not. Null before the first answer.
  int? _lastFee;
  int _token = 0;

  /// True while a read is on the wire, and the last request made during it, so
  /// a burst of cart changes is priced once at the end.
  bool _inFlight = false;
  Future<void> Function()? _queued;

  /// True while the order is being priced; Place order waits for it.
  bool get reading => _reading;

  /// True when the last read was refused or never reached the server. The
  /// screen says so and offers a retry; it does not fall back to a number.
  bool get failed => _failed;

  /// Why the last read was refused, in the server's own words (`quote_cart:<code>`
  /// from 0359), or null when nothing came back at all. The screen turns it into
  /// the one sentence that reason deserves; a bare [failed] could only say the
  /// same thing for all nine of them.
  String? get failureCode => _failureCode;

  /// The server's answer for the cart as it stands, or null before one lands.
  CartQuote? get quote => _quote;

  /// The fee the server will charge, or null when there is no quote yet.
  int? get feePiasters => _quote?.deliveryFeePiasters;

  /// The server's total for the cart, or null when there is no quote yet.
  int? get totalPiasters => _quote?.totalPiasters;

  /// True when the address is outside the delivery range.
  bool get outOfRange => _quote?.outOfRange ?? false;

  /// Prices the cart as it stands, for the address the order will go to. A
  /// newer read wins, so a slow answer for an older cart never lands on a
  /// newer one.
  ///
  /// A stepper tap re-prices the cart, and a customer taps faster than a quote
  /// answers. While one read is in flight only the last request is kept, so a
  /// burst of taps costs one call plus one trailing call instead of one call
  /// per tap; [reading] stays true across both, so Place order never offers a
  /// total the server has not agreed to.
  Future<void> read(
    List<CartVendorPart> parts,
    Fulfilment fulfilment, {
    String? addressId,
  }) {
    if (_inFlight) {
      // The answer on the wire was priced for the cart as it was before this
      // change, and applying it would write those prices onto a cart that has
      // moved - dropping the line the customer just added, because the quote
      // never priced it. Bumping the token discards it, and the queued read
      // prices the cart as it now stands.
      _token++;
      _queued = () => read(parts, fulfilment, addressId: addressId);
      return Future<void>.value();
    }
    return _read(parts, fulfilment, addressId: addressId);
  }

  Future<void> _read(
    List<CartVendorPart> parts,
    Fulfilment fulfilment, {
    String? addressId,
  }) async {
    _inFlight = true;
    try {
      await _readNow(parts, fulfilment, addressId: addressId);
    } finally {
      _inFlight = false;
      final queued = _queued;
      _queued = null;
      if (queued != null) await queued();
    }
  }

  /// The code the screen maps. 0359 raises `no_address` both for a customer
  /// with no address and for an address deleted on another phone; a read that
  /// named an address can only be the second one, and the customer with other
  /// addresses saved needs the line that says to pick another.
  String _refusalCode(String code, String? addressId) {
    if (code != 'quote_cart:no_address' || addressId == null) return code;
    if (!hasAnotherAddress()) return code;
    onAddressGone?.call();
    return 'quote_cart:address_gone';
  }

  Future<void> _readNow(
    List<CartVendorPart> parts,
    Fulfilment fulfilment, {
    String? addressId,
  }) async {
    final who = source;
    if (who == null) return;
    if (parts.isEmpty) {
      // Nothing to price. This is also where a read queued by a cart that was
      // emptied mid-quote lands, so the flag is cleared here too: the answer in
      // flight was discarded by the token bump, and if this branch left
      // `reading` true nothing would ever clear it and Place order would stay
      // disabled for good.
      _reading = false;
      if (_quote == null && _lastFee == null && !_failed) return;
      _token++;
      _quote = null;
      _lastFee = null;
      _failed = false;
      _failureCode = null;
      onChanged();
      return;
    }
    final token = ++_token;
    _reading = true;
    _failed = false;
    _failureCode = null;
    onChanged();
    try {
      final quote = await who.quoteCart(
        lines: [
          for (final part in parts)
            for (final line in part.lines)
              OrderLine(
                variantId: line.product.id,
                quantity: line.quantity,
                optionIds: [for (final option in line.options) option.id],
                weightOptionId: line.weightOption?.id,
              ),
        ],
        fulfilment: fulfilment,
        addressId: addressId,
      );
      if (token != _token) return;
      // a fee that moved is a code priced against the wrong number (0144), even
      // when no line price did
      final feeMoved =
          _lastFee != null && _lastFee != quote.deliveryFeePiasters;
      _lastFee = quote.deliveryFeePiasters;
      _quote = quote;
      _failureCode = null;
      // the server's price for each line, for exactly the choices it was asked
      // about: a line whose add-on moved shows the new number, and a line the
      // quote refused leaves the cart
      final seam = cart;
      final applied = seam?.applyQuotedPrices([
        for (final line in quote.lines)
          QuotedLinePrice(
            variantId: line.variantId,
            optionIds: line.optionIds,
            unitPricePiasters: line.unitPricePiasters,
            weightOptionId: line.weightOptionId,
          ),
      ]);
      if (applied != null && applied.changed) onPricesMoved?.call(applied);
      // a cart that moved re-prices an applied code through its own listener;
      // a quote that only moved the fee has nothing else to do it, and the code
      // would keep a discount taken off the old fee
      if (feeMoved && !(applied?.changed ?? false)) onFeeMoved?.call();
    } on OrderFailure catch (refusal) {
      // the server answered and refused the cart: the code it sent is the only
      // thing that tells the nine refusals of 0359 apart, so it is kept
      if (token != _token) return;
      _quote = null;
      _failed = true;
      _failureCode = _refusalCode(refusal.code, addressId);
    } on Object {
      // offline, or the cart is not quotable right now: no total, and the
      // screen says so. A number here would be one the server never agreed to.
      if (token != _token) return;
      _quote = null;
      _failed = true;
      // nothing came back, so there is no reason to name
      _failureCode = null;
    }
    _reading = false;
    onChanged();
  }
}
