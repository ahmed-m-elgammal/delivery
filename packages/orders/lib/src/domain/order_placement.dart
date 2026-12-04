/// Placing and cancelling an order through the backend (0035, 0036).
///
/// The client sends WHAT it wants, never a price: variant ids, quantities and
/// notes. Every number is computed server-side (`place_order`), so nothing here
/// carries money except for display.
library;

/// One line of the order: what the customer picked and how many.
class OrderLine {
  const OrderLine({
    required this.variantId,
    required this.quantity,
    this.note = '',
  });

  /// The item variant id. The catalog's product id IS the variant id, which is
  /// what an order line points at.
  final String variantId;
  final int quantity;

  /// The customer's words for this line; empty when they left it blank.
  final String note;

  Map<String, dynamic> toJson() => {
    'variant_id': variantId,
    'quantity': quantity,
    if (note.trim().isNotEmpty) 'note': note.trim(),
  };
}

/// What checkout asks the server to create.
class PlaceOrderRequest {
  const PlaceOrderRequest({required this.lines, this.promoCode});

  final List<OrderLine> lines;

  /// A code the customer typed; the server decides whether it applies.
  final String? promoCode;
}

/// The customer's stored address, as checkout shows it. The location is
/// server-side only: the app never needs the point, and there is no pin-drop
/// map in v1.
class CustomerAddress {
  const CustomerAddress({
    required this.id,
    required this.line,
    required this.phone,
  });

  final String id;
  final String line;
  final String phone;
}

/// A placement or cancel the server refused, carrying the backend's own code
/// (`place_order:<code>` / `cancel_order:<code>`), never server prose. The
/// presentation maps the code to a localized line.
class OrderFailure implements Exception {
  const OrderFailure(this.code);

  /// For example `place_order:vendor_closed`, or [noAddress].
  final String code;

  /// No stored address to deliver to. Not a server code: the app has to say
  /// plainly that there is no address, and the customer cannot order yet.
  static const noAddress = 'place_order:no_address';

  /// True when the failure is the missing-address one, so checkout can route to
  /// the address screen instead of dead-ending.
  bool get isMissingAddress => code == noAddress;

  @override
  String toString() => 'OrderFailure($code)';
}

/// The ordering path the cart and the tracking screen use.
abstract interface class OrderPlacement {
  /// The customer's default address, or null when they have none stored.
  Future<CustomerAddress?> defaultAddress();

  /// Saves an address for the customer and returns it. The server builds the
  /// point from the coordinates and keeps one default; the app never writes the
  /// table itself.
  Future<CustomerAddress> addAddress({
    required String line,
    required String phone,
    required double latitude,
    required double longitude,
    String? label,
  });

  /// Places the order to the default address and returns the new order id.
  /// Throws [OrderFailure] with the server's code.
  Future<String> placeOrder(PlaceOrderRequest request);

  /// Cancels the whole order. The server re-checks the window and acceptance
  /// (rules-v1 6.1); the caller's own check is only for the button state.
  Future<void> cancelOrder(String orderId, {String reason = ''});
}
