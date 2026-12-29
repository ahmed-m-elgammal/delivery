import 'package:core/core.dart';

import '../domain/address_book.dart';
import '../domain/cart_quote.dart';
import '../domain/order_placement.dart';
import '../domain/schedule_slot_source.dart';
import 'orders_gateway.dart';

/// The ordering path on the backend (0035, 0036), behind [OrderPlacement] so
/// the cart and the tracking screen never touch rows or RPC names.
class SupabaseOrderPlacement
    implements
        OrderPlacement,
        CartQuoteSource,
        AddressBook,
        ScheduleSlotSource {
  SupabaseOrderPlacement(this._gateway);

  final OrdersGateway _gateway;

  @override
  Future<List<DateTime>> scheduleSlots(List<String> vendorIds) async {
    final rows = await _gateway.scheduleSlots(vendorIds);
    final slots = <DateTime>[];
    for (final row in rows) {
      final at = AppInstant.parse(row);
      if (at != null) slots.add(at);
    }
    return slots;
  }

  @override
  Future<List<CustomerAddress>> addresses() async {
    final rows = await _gateway.addresses();
    return [for (final row in rows) _address(row)];
  }

  /// One gateway row as the customer's address. The label is the customer's own
  /// words and may be missing; the default flag is the server's, and the point
  /// comes from the generated lat/lon columns (0230) so the address form can
  /// match a new pin to a door it already knows.
  ///
  /// The four parts of the door come back with it (0156): they are the only
  /// record of what the customer typed about their floor, flat, the building
  /// beside theirs and what the rider should know, and the picker draws them so
  /// a wrong one can be seen and fixed.
  CustomerAddress _address(Map<String, dynamic> row) => CustomerAddress(
    id: row['id'] as String,
    line: (row['line'] as String?) ?? '',
    phone: (row['phone'] as String?) ?? '',
    label: row['label'] as String?,
    isDefault: row['is_default'] as bool? ?? false,
    latitude: (row['lat'] as num?)?.toDouble(),
    longitude: (row['lon'] as num?)?.toDouble(),
    floor: _orNull(row['floor'] as String?),
    apartment: _orNull(row['apartment'] as String?),
    landmark: _orNull(row['landmark'] as String?),
    note: _orNull(row['note'] as String?),
  );

  /// Trimmed, or null when there is nothing but spaces: an address saved before
  /// 0156 and one saved with the fields left blank read the same way here.
  static String? _orNull(String? value) {
    final trimmed = (value ?? '').trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  @override
  Future<CustomerAddress?> defaultAddress() async {
    // the gateway orders the default first; an address with no default set
    // still counts, because the customer has nowhere else to send the order
    final saved = await addresses();
    return saved.isEmpty ? null : saved.first;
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
    double? latitude,
    double? longitude,
    String? label,
    String? floor,
    String? apartment,
    String? landmark,
    String? note,
  }) async {
    final id = await _gateway.addAddress(
      line: line,
      phone: phone,
      latitude: latitude,
      longitude: longitude,
      label: label,
      floor: floor,
      apartment: apartment,
      landmark: landmark,
      note: note,
    );
    return CustomerAddress(
      id: id,
      line: line,
      phone: phone,
      label: label,
      floor: floor,
      apartment: apartment,
      landmark: landmark,
      note: note,
      latitude: latitude,
      longitude: longitude,
    );
  }

  @override
  Future<CartQuote> quoteCart({
    required List<OrderLine> lines,
    required Fulfilment fulfilment,
    String? addressId,
  }) async => CartQuote.fromJson(
    await _gateway.quoteCart(
      lines: [for (final line in lines) line.toJson()],
      fulfilment: fulfilment.wire,
      addressId: addressId,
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
    // the address checkout showed is the one the order goes to; only a build
    // with no picker falls back to the default
    final addressId = delivery
        ? request.addressId ?? (await defaultAddress())?.id
        : null;
    if (delivery && addressId == null) {
      // said plainly in the app: without a stored address there is nothing to
      // deliver to
      throw const OrderFailure(OrderFailure.noAddress);
    }
    return _gateway.placeOrder(
      addressId: addressId,
      lines: [for (final line in request.lines) line.toJson()],
      promoCode: request.promoCode,
      fulfilment: request.fulfilment,
      idempotencyKey: request.idempotencyKey,
      note: request.note,
      scheduledFor: request.scheduledFor,
      // the total checkout showed, so the server can refuse a number that
      // moved under the customer instead of charging it (0366)
      expectedTotalPiasters: request.expectedTotalPiasters,
    );
  }

  @override
  Future<void> cancelOrder(String orderId, {String reason = ''}) =>
      _gateway.cancelOrder(orderId: orderId, reason: reason);
}
