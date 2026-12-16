import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';
import 'package:orders/orders.dart';
// the card itself is internal to the package; the test reaches it directly
// rather than widening the public API for a test's sake
import 'package:orders/src/presentation/widgets/tracking_part_card.dart';

/// The refused part on the customer's tracking card (0212, 0217): the reason in
/// their own words, and one line saying what it means for their money.
void main() {
  setUpAll(loadBrandFonts);

  Map<String, dynamic> order({required Object? outcomes}) => {
    'id': 'af210000-0000-4000-8000-000000000001',
    'derived_status': 'cancelled',
    'placed_at': '2026-12-05T05:24:00+00:00',
    'items_total': 8000,
    'delivery_fee_total': 2500,
    'total_payable': 10500,
    'order_parts': [
      {
        'id': 'p1',
        'vendor_id': 'v1',
        'flow_code': 'delivery_platform',
        'status_code': 'refused',
        'items_total': 8000,
        'vendors': {'name': {'ar': 'مطعم', 'en': 'Resto'}},
        'order_items': [
          {'quantity': 1, 'unit_price': 8000, 'line_total': 8000},
        ],
        'part_outcomes': outcomes,
      },
    ],
    'order_events': [
      {
        'status_code': 'refused',
        'part_id': 'p1',
        'at': '2026-12-05T05:40:00+00:00',
        'actor_role': 'rider',
      },
    ],
  };

  const steps = [
    {
      'flow_code': 'delivery_platform',
      'code': 'picked_up',
      'position': 50,
      'text_key': 'status.picked_up',
      'kind': 'normal',
      'is_terminal': false,
    },
    {
      'flow_code': 'delivery_platform',
      'code': 'refused',
      'position': 92,
      'text_key': 'status.refused',
      'kind': 'cancel',
      'is_terminal': true,
    },
  ];

  final decision = {
    'reason_code': 'wrong_item',
    'fee_piasters': 2500,
    'food_piasters': 8000,
    'returnable_piasters': 0,
    'payer_fee': 'platform',
    'payer_food': 'platform',
    'payer_returnable': null,
  };

  OrderTrackingDetail parse(Object? outcomes) => OrdersMapper.tracking(
    order(outcomes: outcomes),
    steps,
    cancelWindowMin: 5,
  );

  test('the embedded decision reaches the part', () {
    final part = parse([decision]).parts.single;
    expect(part.refusal, isNotNull);
    expect(part.refusal!.reasonCode, 'wrong_item');
  });

  test('the platform paying means the customer was charged nothing', () {
    final part = parse([decision]).parts.single;
    expect(part.refusal!.chargedPiasters, 0);
  });

  test('what the customer owes is only the lines the map puts on them', () {
    final charged = {
      ...decision,
      'payer_fee': 'customer',
      'payer_food': 'customer',
    };
    final part = parse([charged]).parts.single;
    expect(part.refusal!.chargedPiasters, 10500);
  });

  test('a part with no decision carries no refusal, in either wire shape', () {
    expect(parse(const []).parts.single.refusal, isNull);
    expect(parse(null).parts.single.refusal, isNull);
  });

  testWidgets('the card says refused, why, and what it cost', (tester) async {
    final part = parse([decision]).parts.single;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...OrdersLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        home: Scaffold(body: TrackingPartCard(part: part)),
      ),
    );
    // the reason in words, never the raw code
    expect(find.textContaining('Wrong item'), findsOneWidget);
    expect(find.textContaining('wrong_item'), findsNothing);
    // and the money line, in the no-charge form the map produced
    expect(find.textContaining('not charged'), findsOneWidget);
  });
}
