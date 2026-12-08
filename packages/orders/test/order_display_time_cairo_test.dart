import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

/// What a phone in Cairo draws for an order placed in Cairo.
///
/// Order af107049 (5 Dec 2026) was placed at 07:24 in Cairo and the tracking
/// timeline read "5:24 AM": a `timestamptz` leaves Postgres as a UTC instant,
/// `DateTime.parse` keeps that moment in UTC, and AppDateFormat prints the wall
/// clock of the DateTime it is handed. So the assertions here are a fixed UTC
/// instant and the exact text the screen draws for it.
///
/// The string is the point. A test that compares the rendered value against
/// another DateTime passes on every device clock, which is how the bug survived
/// the fix that first went in.
///
/// They can only prove anything on a Cairo clock: on a UTC clock the correct
/// code draws "5:24 AM" too, and no assertion inside one process can tell the
/// two apart. So the process clock is checked here, the tests skip elsewhere,
/// and CI runs this file with TZ=Africa/Cairo and fails if it skipped (the
/// "order times" step in .github/workflows/ci.yml).
///
/// The policy these tests pin, written here so whoever changes it finds it next
/// to the proof: order times are drawn on the device's own clock. That is a
/// device-local choice, not fixed Cairo time, and it is a builder's call
/// (decisions-log, 5 Dec 2026) that Ali has not confirmed, so a customer
/// travelling would see their own clock. Switching to fixed Cairo time is one
/// line, app_instant.dart:19.
///
/// Vendor opening times are the deliberate exception. `next_open_local` is a
/// bare Cairo wall clock (catalog_mapper.dart:38), a fact about the shop rather
/// than a moment, so it prints the same in every zone. Converting it to the
/// device clock would open a Cairo shop at the wrong hour for a customer in
/// another zone. Two policies on purpose, not an oversight.
const _placedAtUtc = '2026-12-05T05:24:00+00:00';

/// The same moment on a Cairo phone (UTC+2), which is what Ali saw as 07:24.
const _cairoClock = '7:24 AM';

/// The UTC clock of the same instant: the string the bug drew.
const _utcClock = '5:24 AM';

/// Late on 5 Dec UTC is already 6 Dec in Cairo, so the date line moves too.
const _latePlacedAtUtc = '2026-12-05T22:30:00+00:00';

const _skip = 'needs a Cairo device clock: run '
    'TZ=Africa/Cairo flutter test test/order_display_time_cairo_test.dart';

bool get _cairoDevice =>
    DateTime.now().timeZoneOffset == const Duration(hours: 2);

const _steps = [
  {
    'flow_code': 'delivery_platform',
    'code': 'placed',
    'position': 10,
    'text_key': 'status.placed',
    'kind': 'normal',
    'is_terminal': false,
  },
  {
    'flow_code': 'delivery_platform',
    'code': 'accepted',
    'position': 20,
    'text_key': 'status.accepted',
    'kind': 'normal',
    'is_terminal': false,
  },
];

/// One order row as the gateway hands it over, placed at [placedAt].
Map<String, dynamic> _order(String placedAt) => {
  'id': 'af107049-0000-4000-8000-000000000001',
  'derived_status': 'placed',
  'placed_at': placedAt,
  'items_total': 34000,
  'total_payable': 36500,
  'order_parts': [
    {
      'id': 'p1',
      'vendor_id': 'v1',
      'flow_code': 'delivery_platform',
      'items_total': 34000,
      'vendors': {'ar': 'أبو طارق', 'en': 'Abu Tarek'},
      'order_items': [
        {'quantity': 1, 'unit_price': 34000, 'line_total': 34000},
      ],
    },
  ],
  'order_events': [
    {'part_id': 'p1', 'status_code': 'placed', 'at': placedAt},
  ],
};

/// The tracking screen, serving the detail the real mapper builds from the row.
class _FixedRepository extends InMemoryOrdersRepository {
  _FixedRepository(this.detail);

  final OrderTrackingDetail? detail;

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => detail;
}

/// Every string on screen, with the space intl puts between a time and its
/// meridiem (U+202F) folded to a plain one, so the assertion is about the clock
/// and not about a glyph.
List<String> _drawn(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(find.byType(Text)))
    (text.data ?? '').replaceAll(RegExp('[\u00a0\u202f]'), ' '),
];

Future<void> _pumpTracking(WidgetTester tester, String placedAt) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final detail = OrdersMapper.tracking(
    _order(placedAt),
    _steps,
    cancelWindowMin: 5,
  );
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: const [
        ...OrdersLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: OrdersLocalizations.supportedLocales,
      home: OrderTrackingScreen(repository: _FixedRepository(detail)),
    ),
  );
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 500)),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpHistory(WidgetTester tester, String placedAt) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: const [
        ...OrdersLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: OrdersLocalizations.supportedLocales,
      home: Scaffold(
        body: PastOrderCard(order: OrdersMapper.pastOrder(_order(placedAt))),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(AppMotion.turnOffForTests);
  tearDownAll(AppMotion.turnOnForTests);

  testWidgets('the tracking timeline draws 7:24 AM for a 07:24 Cairo order', (
    tester,
  ) async {
    if (!_cairoDevice) {
      markTestSkipped(_skip);
      return;
    }
    await _pumpTracking(tester, _placedAtUtc);

    final drawn = _drawn(tester);
    expect(drawn, contains(_cairoClock));
    expect(drawn, isNot(contains(_utcClock)));
  });

  testWidgets('the history row reads the Cairo day, not the UTC day', (
    tester,
  ) async {
    if (!_cairoDevice) {
      markTestSkipped(_skip);
      return;
    }
    // 22:30 UTC on 5 Dec is 00:30 on 6 Dec in Cairo.
    await _pumpHistory(tester, _latePlacedAtUtc);

    final drawn = _drawn(tester);
    expect(drawn.where((line) => line.contains('6 Dec')), isNotEmpty);
    expect(drawn.where((line) => line.contains('5 Dec')), isEmpty);
  });
}
