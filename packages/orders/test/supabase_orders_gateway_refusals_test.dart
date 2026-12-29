import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:test_harness/test_harness.dart';

/// What `SupabaseOrdersGateway` does when the answer is a refusal rather than a
/// row: the quote's own codes, the code PostgREST sends in place of one when the
/// session ended, a body that is not a quote, and the table rules an address can
/// break.
void main() {
  const quote = '/rest/v1/rpc/quote_cart';
  const add = '/rest/v1/rpc/add_address';
  const line = [
    {'variant_id': 'c0a1f000-0000-4000-8000-00000000000a', 'quantity': 1},
  ];

  late SupabaseClient client;
  late RecordedPostgrest recorded;

  SupabaseOrdersGateway gateway(
    String path,
    String body, {
    int status = 400,
  }) {
    recorded = RecordedPostgrest({path: body}, status: status);
    client = SupabaseClient(
      'https://recorded.supabase.co',
      'anon-key',
      httpClient: recorded,
    );
    addTearDown(client.dispose);
    return SupabaseOrdersGateway(client);
  }

  Matcher refuses(String code) => throwsA(
    isA<OrderFailure>().having((failure) => failure.code, 'code', code),
  );

  test('a refused quote keeps the code the server raised', () async {
    // PostgREST answers a raised `quote_cart:<code>` with 400 and the code in
    // the message. Without this the cart sees an anonymous failure and can only
    // blame the connection for all nine refusals of 0359.
    final orders = gateway(quote, '{"message":"quote_cart:no_address"}');

    await expectLater(
      orders.quoteCart(lines: line, fulfilment: 'delivery'),
      refuses('quote_cart:no_address'),
    );
  });

  test('a signed-out quote is the signed-out code, not a mystery', () async {
    // quote_cart is granted to authenticated only, so a session that ended is
    // refused before the function runs: 42501, and no quote_cart code at all
    final orders = gateway(
      quote,
      '{"message":"permission denied for function quote_cart","code":"42501"}',
      status: 401,
    );

    await expectLater(
      orders.quoteCart(lines: line, fulfilment: 'delivery'),
      refuses('quote_cart:not_signed_in'),
    );
  });

  test('an expired session is the signed-out code too', () async {
    final orders = gateway(
      quote,
      '{"message":"JWT expired","code":"PGRST301"}',
      status: 401,
    );

    await expectLater(
      orders.quoteCart(lines: line, fulfilment: 'delivery'),
      refuses('quote_cart:not_signed_in'),
    );
  });

  test('a quote body with no numbers is refused, never priced at zero', () async {
    // a 200 with {} used to parse into a quote of zeros: the card drew EGP 0.00
    // and Place order enabled on a total no server ever agreed to
    final orders = gateway(quote, '{}', status: 200);

    await expectLater(
      orders.quoteCart(lines: line, fulfilment: 'delivery'),
      refuses('quote_cart:invalid_body'),
    );
  });

  test('a quote body that is not an object is refused the same way', () async {
    final orders = gateway(quote, '', status: 200);

    await expectLater(
      orders.quoteCart(lines: line, fulfilment: 'delivery'),
      refuses('quote_cart:invalid_body'),
    );
  });

  test('the line constraint keeps its own code', () async {
    // 0086's constraint reaches PostgREST as 23514 with Postgres' own sentence.
    // The rule it breaks is the line rule, which the app has a line for.
    final orders = gateway(
      add,
      '{"message":"new row for relation \\"addresses\\" violates check '
          'constraint \\"addresses_line_is_an_address\\"","code":"23514"}',
    );

    await expectLater(
      orders.addAddress(line: '25-', phone: '01000000001'),
      refuses('add_address:invalid_line'),
    );
  });

  test('a lookalike constraint name is not the line rule', () async {
    // a loose match on the words would fire here: 0175's constraint is one
    // rename away from carrying both, and a customer would be told to rewrite
    // a line that is fine
    final orders = gateway(
      add,
      '{"message":"new row for relation \\"addresses\\" violates check '
          'constraint \\"addresses_line_or_an_address\\"","code":"23514"}',
    );

    await expectLater(
      orders.addAddress(line: '12 Nile street', phone: '01000000001'),
      refuses('add_address:blocked'),
    );
  });

  test('the constraint the gateway names is the one 0086 creates', () {
    // the name is the contract between the migration and the app, so it is
    // pinned against the migration itself rather than against a copy of it
    final sql = File(
      '../../supabase/migrations/0086_address_line_must_be_an_address.sql',
    ).readAsStringSync();

    expect(sql, contains(SupabaseOrdersGateway.lineConstraint));
  });

  test('another check constraint is not called the line rule', () async {
    // addresses carries four rules (0086, 0156, 0173, 0175). Naming the line
    // rule for a details violation tells the customer to rewrite a line that is
    // fine, which is how a good address gets refused with the wrong words.
    final orders = gateway(
      add,
      '{"message":"new row for relation \\"addresses\\" violates check '
          'constraint \\"addresses_details_are_short\\"","code":"23514"}',
    );

    await expectLater(
      orders.addAddress(line: '12 Nile street', phone: '01000000001'),
      refuses('add_address:blocked'),
    );
  });
}
