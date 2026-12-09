import 'order_placement.dart';

/// The delivery fee the server will charge, before the order exists (0079).
///
/// The cart cannot work the fee out itself: the card shows `from_fee`, which is
/// `base_delivery_fee`, and that is only the whole fee in flat mode. So the cart
/// asks the backend and shows its number, the same one `place_order` charges.
class CartQuote {
  const CartQuote({
    required this.itemsTotalPiasters,
    required this.deliveryFeePiasters,
    required this.totalPiasters,
    required this.mode,
    this.outOfRange = false,
  });

  final int itemsTotalPiasters;
  final int deliveryFeePiasters;
  final int totalPiasters;

  /// Which fee mode the server priced: `flat` or `per_distance`.
  final String mode;

  /// True when the address is outside the delivery range.
  final bool outOfRange;

  factory CartQuote.fromJson(Map<String, dynamic> json) => CartQuote(
    itemsTotalPiasters: (json['items_total'] as num?)?.toInt() ?? 0,
    deliveryFeePiasters: (json['delivery_fee'] as num?)?.toInt() ?? 0,
    totalPiasters: (json['total'] as num?)?.toInt() ?? 0,
    mode: (json['mode'] as String?) ?? 'flat',
    outOfRange: (json['out_of_range'] as bool?) ?? false,
  );
}

/// Who the cart asks for a quote. Kept apart from OrderPlacement so a build or a
/// test can have one without the other.
abstract interface class CartQuoteSource {
  /// Prices the cart's fee for the address the order will go to and the
  /// fulfilment the customer picked. A null [addressId] prices the customer's
  /// default address, which is what a build with no picker sends.
  Future<CartQuote> quoteCart({
    required List<OrderLine> lines,
    required Fulfilment fulfilment,
    String? addressId,
  });
}
