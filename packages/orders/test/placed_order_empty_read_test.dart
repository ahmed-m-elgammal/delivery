import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';

/// What the placed summary says when the order was created but the read that
/// follows it came back empty.
///
/// `PlacedOrder.totalPiasters` is the number the client asked for. The order
/// row is the only place the total the server created lives, so when that read
/// returns nothing the summary must carry no total at all: printing the
/// client's number as the order's would also make the success state's
/// changed-total comparison read equal when it is not.
///
/// Its own file because the read suite is at the 350-line cap.
void main() {
  test('an empty read after placing leaves the total unknown, not the '
      "client's", () async {
    final repo = SupabaseOrdersRepository(const _Gateway(), const _Placement());
    final summary = await repo.placeOrder(
      const PlacedOrder(
        vendorCount: 1,
        itemCount: 2,
        totalPiasters: 36500,
        parts: [],
        lines: [OrderLine(variantId: 'v1', quantity: 2)],
      ),
    );
    expect(summary.totalPiasters, isNull);
    // the number lives on the row that could not be read, so this is the
    // pre-0134 code of the id the placement returned - still a code the admin
    // search matches (0134) - and never a slice of the uuid that matched
    // nothing
    expect(summary.displayId, 'MK-F80000');
    expect(summary.itemCount, 2);
    expect(summary.vendorCount, 1);
    expect(summary.payment, PaymentMethod.cashOnDelivery);
    expect(summary.statusCode, 'placed');
  });
}

/// Places, then answers the follow-up read with nothing.
class _Gateway implements OrdersGateway {

  @override
  Future<List<dynamic>> scheduleSlots(List<String> vendorIds) async => const [];
  const _Gateway();

  @override
  Future<String> placeOrder({
    required List<Map<String, dynamic>> lines,
    String? promoCode,
    Fulfilment fulfilment = Fulfilment.delivery,
    String? idempotencyKey,
    required String? addressId,
    String? note,
    DateTime? scheduledFor,
    int? expectedTotalPiasters,
  }) async => 'f8000000-0000-4000-8000-000000000001';

  @override
  Future<Map<String, dynamic>?> order(String id) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} is not part of this test');
}

/// Hands the request straight through; the gateway above decides the answer.
class _Placement implements OrderPlacement {
  const _Placement();

  @override
  Future<String> placeOrder(PlaceOrderRequest request) =>
      const _Gateway().placeOrder(
        lines: [for (final line in request.lines) line.toJson()],
        promoCode: request.promoCode,
        fulfilment: request.fulfilment,
        idempotencyKey: request.idempotencyKey,
        addressId: request.addressId,
        note: request.note,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} is not part of this test');
}
