import 'package:catalog/catalog.dart';
import 'package:flutter/foundation.dart';
import 'package:orders/orders.dart';

import 'cart_quote_reader.dart';

/// The cart's price and the two moments it is taken again: when the cart
/// changes, and when the customer taps Place order.
///
/// Its own object because the view model is at the file-size cap, and because
/// "what number is the customer looking at, and how old is it" is one story:
/// the quote in hand, the address it was priced for, and whether a tap found a
/// different number from the one on the button (0366).
class CartPricing {
  CartPricing({
    required CartQuoteSource? source,
    required CartRepository cart,
    required this.parts,
    required this.fulfilment,
    required this.addressId,
    required VoidCallback onChanged,
    required void Function(CartRefresh refresh) onPricesMoved,
    required VoidCallback onFeeMoved,
    required this.discount,
    bool Function()? hasAnotherAddress,
    VoidCallback? onAddressGone,
  }) : _reader = CartQuoteReader(
         source: source,
         onChanged: onChanged,
         cart: cart,
         onPricesMoved: onPricesMoved,
         onFeeMoved: onFeeMoved,
         hasAnotherAddress: hasAnotherAddress ?? _noneSaved,
         onAddressGone: onAddressGone,
       );

  static bool _noneSaved() => false;

  final CartQuoteReader _reader;

  /// The cart as it stands, read when the cart is priced again.
  final List<CartVendorPart> Function() parts;

  /// Delivered or collected: pickup has no delivery fee to price.
  final Fulfilment Function() fulfilment;

  /// The address this order goes to, or null before the book has loaded.
  final String? Function() addressId;

  /// The backend's discount for the applied code: the quote is what the items
  /// and the fee cost, and the customer is shown that minus this.
  final int Function() discount;

  /// The address the quote in hand was priced for, so a book that only reports
  /// its loading does not throw away the number on screen.
  String? _pricedFor;

  bool _moved = false;

  /// The server's answer for this cart, or null before one lands.
  CartQuote? get quote => _reader.quote;

  /// True while a read is on the wire; Place order waits for it.
  bool get reading => _reader.reading;

  /// True when the last read was refused or never reached the server.
  bool get failed => _reader.failed;

  /// The server's reason for the last refusal, or null when nothing came back.
  String? get failureCode => _reader.failureCode;

  /// True when the last tap found a total the customer never saw (0366).
  bool get moved => _moved;

  /// The fee the server will charge, or null when there is no quote yet.
  int? get feePiasters => _reader.feePiasters;

  /// The server's total for the cart, or null when there is no quote yet.
  int? get totalPiasters => _reader.totalPiasters;

  /// True when the address is outside the delivery range.
  bool get outOfRange => _reader.outOfRange;

  /// Prices the cart for the address this order goes to, never the default one.
  Future<void> read() {
    _pricedFor = addressId();
    return _reader.read(parts(), fulfilment(), addressId: _pricedFor);
  }

  /// Prices the cart again only when the address actually changed: the book
  /// also emits when it starts and finishes reading.
  void readForAddress() {
    if (addressId() == _pricedFor) return;
    read();
  }

  /// The customer tapped Place order: price the cart once more and answer what
  /// the server now says, so the tap is compared with the number on the button
  /// in one place. [moved] is set when the answer differs from [shown].
  Future<int?> readAtTap(int? shown) async {
    await read();
    final quoted = totalPiasters;
    // the same subtraction the summary shows, so this compares two numbers the
    // customer would read rather than a total against a discount
    final priced = quoted == null ? null : quoted - discount();
    _moved = priced == null || priced != shown;
    return priced;
  }

  /// The screen came back from the background: the quote on it may be hours
  /// old, and it is the only number the customer is shown.
  void refresh() => read();

  /// A read the customer asked for after a refusal.
  void retry() => read();

  /// The order was placed, or the cart changed under a moved total: nothing is
  /// left to explain.
  void clearMoved() => _moved = false;
}
