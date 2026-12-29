
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:test_harness/test_harness.dart';

import 'support/orders_wire_payloads.dart';

/// `SupabaseOrdersGateway` against the rows PostgREST really sends.
///
/// The bodies in `support/orders_wire_payloads.dart` are the database's own
/// answers for the columns the gateway selects: a two-vendor order, the same
/// order in a list, the status config, and a cart quote. A column renamed in a
/// migration, or a function that answers a different shape, fails here instead
/// of on a customer's phone.
void main() {
  const quote = '/rest/v1/rpc/quote_cart';
  const orders = '/rest/v1/orders';
  const steps = '/rest/v1/status_steps';

  late SupabaseClient client;
  late RecordedPostgrest recorded;

  SupabaseOrdersGateway reading(Map<String, String> bodies) {
    recorded = RecordedPostgrest(bodies);
    client = SupabaseClient(
      'https://recorded.supabase.co',
      'anon-key',
      httpClient: recorded,
    );
    addTearDown(client.dispose);
    return SupabaseOrdersGateway(client);
  }

  test('the quote is the fee place_order will charge', () async {
    final row = await reading({quote: quoteCartPayload}).quoteCart(
      lines: [
        {'variant_id': 'c0a1f000-0000-4000-8000-00000000000a', 'quantity': 1},
        {'variant_id': 'c0a1f000-0000-4000-8000-00000000000b', 'quantity': 10},
      ],
      fulfilment: 'delivery',
      addressId: 'c0a1d000-0000-4000-8000-000000000001',
    );

    expect(recorded.paths, [quote]);
    expect(recorded.paramsTo(quote), {
      'p_address_id': 'c0a1d000-0000-4000-8000-000000000001',
      'p_lines': [
        {'variant_id': 'c0a1f000-0000-4000-8000-00000000000a', 'quantity': 1},
        {'variant_id': 'c0a1f000-0000-4000-8000-00000000000b', 'quantity': 10},
      ],
      'p_fulfilment': 'delivery',
    });

    final parsed = CartQuote.fromJson(row);
    expect(parsed.itemsTotalPiasters, 14000);
    expect(parsed.deliveryFeePiasters, 3125);
    expect(parsed.totalPiasters, 17125);
    expect(parsed.mode, 'flat');
    expect(parsed.outOfRange, isFalse);
  });

  test('one order carries both parts, their vendors and the events', () async {
    final row = await reading({orders: orderRowPayload}).order(
      'c0a13000-0000-4000-8000-000000000001',
    );

    expect(recorded.paths, [orders]);
    expect(recorded.requestTo(orders).url.queryParameters['id'], 'eq.c0a13000-0000-4000-8000-000000000001');
    expect(row, isNotNull);

    final detail = OrdersMapper.tracking(
      row!,
      (jsonDecode(statusStepsPayload) as List).cast<Map<String, dynamic>>(),
      cancelWindowMin: 5,
    );
    expect(detail.displayId, 'MK-001234');
    expect(detail.vendorCount, 2);
    expect(detail.itemCount, 11);
    expect(detail.totalPiasters, 9125);
    // the money the door asks for, each line the server's own column
    expect(detail.itemsTotalPiasters, 6000);
    expect(detail.deliveryFeePiasters, 3125);
    expect(detail.discountPiasters, 0);
    expect(detail.paymentMethod, 'cash');
    expect(detail.hasMoneyBreakdown, isTrue);
    // two vendors: two riders collect, so no single amount is "cash at the door"
    expect(detail.oneBagAtTheDoor, isFalse);
    expect(detail.isPickup, isFalse);
    expect(
      detail.parts.every((part) => part.flowCode == 'delivery_platform'),
      isTrue,
    );
    expect(detail.parts, hasLength(2));

    final grill = detail.parts.first;
    final market = detail.parts.last;
    expect(grill.vendorNameEn, 'Nile Grill');
    expect(market.vendorNameEn, 'Noor Market');
    expect(grill.totalPiasters, 1000);
    expect(market.totalPiasters, 5000);
    expect(grill.itemCount, 1);
    expect(market.itemCount, 10);
    // each part walks its own flow, from the config the server sends
    expect(grill.flow.map((s) => s.code), [
      'placed',
      'accepted',
      'preparing',
      'ready',
      'picked_up',
      'on_the_way',
      'delivered',
      'cancelled',
      'rejected',
    ]);
    expect(grill.currentStep.code, 'picked_up');
    expect(market.currentStep.code, 'ready');
    expect(grill.reachedAt('accepted'), isNotNull);
    expect(market.reachedAt('picked_up'), isNull);
  });

  test('the list read keeps both parts of the order', () async {
    final rows = await reading({orders: ordersListPayload}).orders();

    expect(recorded.paths, [orders]);
    expect(rows, hasLength(1));
    final detail = OrdersMapper.ordersData(
      rows,
      (jsonDecode(statusStepsPayload) as List).cast<Map<String, dynamic>>(),
    );
    expect(detail.activeOrder?.vendorCount, 2);
    expect(detail.activeOrder?.itemCount, 11);
    expect(detail.activeOrder?.totalPiasters, 9125);
  });

  test('the status config is read whole', () async {
    final rows = await reading({steps: statusStepsPayload}).statusSteps();

    expect(recorded.paths, [steps]);
    expect(rows, hasLength(25));
    final platform = rows.where((s) => s['flow_code'] == 'delivery_platform');
    expect(platform.map((s) => s['code']), [
      'placed',
      'accepted',
      'preparing',
      'ready',
      'picked_up',
      'on_the_way',
      'delivered',
      'cancelled',
      'rejected',
    ]);
    expect(
      rows.firstWhere((s) => s['code'] == 'delivered')['is_terminal'],
      isTrue,
    );
  });

  test('a refused quote keeps the code the server raised', () async {
    // PostgREST answers a raised `quote_cart:<code>` with 400 and the code in
    // the message. Without this the cart sees an anonymous failure and can only
    // blame the connection for all nine refusals of 0359.
    recorded = RecordedPostgrest(
      {quote: '{"message":"quote_cart:no_address"}'},
      status: 400,
    );
    client = SupabaseClient(
      'https://recorded.supabase.co',
      'anon-key',
      httpClient: recorded,
    );
    addTearDown(client.dispose);

    await expectLater(
      SupabaseOrdersGateway(client).quoteCart(
        lines: [
          {'variant_id': 'c0a1f000-0000-4000-8000-00000000000a', 'quantity': 1},
        ],
        fulfilment: 'delivery',
      ),
      throwsA(
        isA<OrderFailure>().having(
          (failure) => failure.code,
          'code',
          'quote_cart:no_address',
        ),
      ),
    );
  });

  test('a check violation on an address is the line rule, not raw prose', () async {
    // 0086's constraint reaches PostgREST as 23514 with Postgres' own sentence.
    // No screen can say that sentence, and the rule it breaks is the line rule
    // the app already has a line for.
    const add = '/rest/v1/rpc/add_address';
    recorded = RecordedPostgrest(
      {
        add:
            '{"message":"new row for relation \\"addresses\\" violates '
            'check constraint \\"addresses_line_is_an_address\\"",'
            '"code":"23514"}',
      },
      status: 400,
    );
    client = SupabaseClient(
      'https://recorded.supabase.co',
      'anon-key',
      httpClient: recorded,
    );
    addTearDown(client.dispose);

    await expectLater(
      SupabaseOrdersGateway(client).addAddress(
        line: '25-',
        phone: '01000000001',
      ),
      throwsA(
        isA<OrderFailure>().having(
          (failure) => failure.code,
          'code',
          'add_address:invalid_line',
        ),
      ),
    );
  });
}
