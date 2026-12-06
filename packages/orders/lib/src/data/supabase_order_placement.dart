import '../domain/cart_quote.dart';
import '../domain/order_placement.dart';
import 'orders_gateway.dart';

/// The ordering path on the backend (0035, 0036), behind [OrderPlacement] so
/// the cart and the tracking screen never touch rows or RPC names.
class SupabaseOrderPlacement implements OrderPlacement, CartQuoteSource {
  SupabaseOrderPlacement(this._gateway);

  final OrdersGateway _gateway;

  @override
  Future<CustomerAddress?> defaultAddress() async {
    final rows = await _gateway.addresses();
    if (rows.isEmpty) return null;
    // the gateway orders the default first; an address with no default set
    // still counts, because the customer has nowhere else to send the order
    final row = rows.first;
    return CustomerAddress(
      id: row['id'] as String,
      line: (row['line'] as String?) ?? '',
      phone: (row['phone'] as String?) ?? '',
    );
  }

  @override
  Future<ProfileStatus> profileStatus() async =>
      ProfileStatus.fromJson(await _gateway.profileStatus());

  @override
  Future<ProfileStatus> saveProfile({String? name, String? phone}) async =>
      ProfileStatus.fromJson(
        await _gateway.saveProfile(name: name, phone: phone),
      );

  @override
  Future<CustomerAddress> addAddress({
    required String line,
    required String phone,
    required double latitude,
    required double longitude,
    String? label,
  }) async {
    final id = await _gateway.addAddress(
      line: line,
      phone: phone,
      latitude: latitude,
      longitude: longitude,
      label: label,
    );
    return CustomerAddress(id: id, line: line, phone: phone);
  }

  @override
  Future<CartQuote> quoteCart({
    required List<OrderLine> lines,
    required Fulfilment fulfilment,
  }) async => CartQuote.fromJson(
    await _gateway.quoteCart(
      lines: [for (final line in lines) line.toJson()],
      fulfilment: fulfilment.wire,
    ),
  );

  @override
  Future<String> placeOrder(PlaceOrderRequest request) async {
    if (request.lines.isEmpty) {
      throw const OrderFailure('place_order:invalid_lines');
    }
    // a pickup order has no address to deliver to (rules-v1 section 9): the
    // customer collects from the branch, so the address read is skipped
    final delivery = request.fulfilment == Fulfilment.delivery;
    final address = delivery ? await defaultAddress() : null;
    if (delivery && address == null) {
      // said plainly in the app: without a stored address there is nothing to
      // deliver to, and v1 has no pin-drop map to add one at checkout
      throw const OrderFailure(OrderFailure.noAddress);
    }
    return _gateway.placeOrder(
      addressId: address?.id,
      lines: [for (final line in request.lines) line.toJson()],
      promoCode: request.promoCode,
      fulfilment: request.fulfilment,
      idempotencyKey: request.idempotencyKey,
    );
  }

  @override
  Future<void> cancelOrder(String orderId, {String reason = ''}) =>
      _gateway.cancelOrder(orderId: orderId, reason: reason);
}
