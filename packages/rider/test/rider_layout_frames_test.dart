import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_done_view.dart';
import 'package:rider/src/presentation/rider_profile_screen.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/fake_account.dart';
import 'support/fake_orders.dart';
import 'support/fake_pool.dart';
import 'support/fake_statement.dart';

/// The rider screens a rider judges the app by, at 320 logical width, in both
/// languages: the pool he claims from, one pool card, the order screen at each
/// step, the Done tab and the profile.
///
/// Same harness as the CI gates (brand fonts, real theme, the fake payloads
/// the server sends), pinned to a narrow phone so the layout is judged at the
/// width where it has to hold. Written with
///   flutter test test/rider_layout_frames_test.dart --update-goldens \
///     --dart-define=RIDER_LAYOUT_FRAMES=true
/// Behind its own define so the normal gate skips it.
const _frames = bool.fromEnvironment('RIDER_LAYOUT_FRAMES');

/// The narrow phone the frames are pinned to: the smallest width the app
/// claims to support.
const double _width = 320;
const double _height = 720;

void main() {
  setUpAll(loadBrandFonts);

  final locales = {'en': const Locale('en'), 'ar': const Locale('ar')};

  final account = FakeAccount(online: true);
  final services = servicesFor(account, onCall: (_) {}, versionLabel: '1.4.0');

  final poolTwo = FakePool([
    poolPayload(
      orders: [
        poolCard(),
        poolCard(
          id: 'o2',
          number: 'MK-4822',
          vendors: [
            poolVendor(
              en: 'The Nile Grill and Seafood Restaurant, Zamalek',
              ar: 'مطعم وكافيه النيل للأسماك والمشويات، الزمالك',
            ),
            poolVendor(en: 'Cairo Sweets', ar: 'حلويات القاهرة'),
          ],
          distance: 2400,
          items: 5,
          foodCash: 24500,
        ),
      ],
    ),
  ]);

  final done = statement(
    balance: 6650,
    collected: 20175,
    earned: 3525,
    handedIn: 10000,
    rows: [
      ledgerRow(
        id: 5,
        kind: RiderLedgerKind.handedIn,
        amount: -10000,
        at: DateTime(2026, 12, 5, 19, 30),
      ),
      // an order's row carries its three figures and its end time, as 0147
      // sends them: a row with a code and no figures is a payload that no
      // longer exists, and a frame drawn from it would show a layout nobody
      // can reach
      ledgerRow(
        id: 4,
        kind: RiderLedgerKind.earning,
        amount: -2275,
        code: 'MK-4459',
      orderId: '00000000-0000-4000-8000-000000004459',
        collected: 11050,
        earned: 2275,
        net: 8775,
        at: DateTime(2026, 12, 5, 15, 31),
        endedAt: DateTime(2026, 12, 5, 15, 30),
      ),
      ledgerRow(
        id: 3,
        kind: RiderLedgerKind.earning,
        amount: -1250,
        code: 'MK-4462',
      orderId: '00000000-0000-4000-8000-000000004462',
        collected: 9125,
        earned: 1250,
        net: 7875,
        at: DateTime(2026, 12, 5, 16, 3),
        endedAt: DateTime(2026, 12, 5, 16, 2),
      ),
      ledgerRow(
        id: 2,
        amount: 9125,
        code: 'MK-4462',
      orderId: '00000000-0000-4000-8000-000000004462',
        collected: 9125,
        earned: 1250,
        net: 7875,
        at: DateTime(2026, 12, 5, 16, 2),
        endedAt: DateTime(2026, 12, 5, 16, 2),
      ),
      ledgerRow(
        id: 1,
        amount: 11050,
        code: 'MK-4459',
      orderId: '00000000-0000-4000-8000-000000004459',
        collected: 11050,
        earned: 2275,
        net: 8775,
        at: DateTime(2026, 12, 5, 15, 30),
        endedAt: DateTime(2026, 12, 5, 15, 30),
      ),
    ],
  );

  final cases = <String, Widget Function()>{
    // The pool as it opens: the online pill, the two tabs, and the orders
    // waiting for a rider.
    'home_pool': () => RiderHomeScreen(
      orders: FakeOrders([payload([], hasActivePart: false)]),
      onSignOut: () {},
      actions: FakeActions([card()]),
      links: RiderOrderLinks(call: (_) {}),
      services: services,
      statements: FakeStatement(first: done),
      pool: poolTwo,
    ),
    // One card on its own, the way a rider reads it before claiming.
    'pool_card': () => Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          RiderPoolCard(
            order: RiderPoolSnapshot.fromJson(poolTwo.payloads.first).orders[1],
            now: DateTime.utc(2026, 12, 5, 10, 5),
            onClaim: () {},
          ),
        ],
      ),
    ),
    'order_ready': () => orderAt('ready'),
    'order_picked_up': () => orderAt('picked_up'),
    'order_on_the_way': () => orderAt('on_the_way'),
    // The Done tab: what is between him and the company, and the ledger.
    'done': () => Scaffold(
      body: RiderDoneView(
        statements: FakeStatement(first: done),
        services: services,
        onCallSupport: () {},
      ),
    ),
    'profile': () => RiderProfileScreen(
      services: services,
      orders: FakeOrders([payload([], hasActivePart: false)]),
      onSignOut: () {},
    ),
  };

  for (final c in cases.entries) {
    for (final l in locales.entries) {
      testWidgets('layout ${c.key} ${l.key}', (t) async {
        await pumpRider(
          t,
          c.value(),
          locale: l.value,
          banner: false,
          width: _width,
          height: _height,
        );
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/rider_layout_${c.key}_${l.key}.png'),
        );
        await t.pumpWidget(const SizedBox());
      }, skip: !_frames);
    }
  }
}

Widget orderAt(String status) => RiderOrderScreen(
  order: RiderOrder.fromJson(card(status: status)),
  actions: FakeActions([card(status: status)]),
  onCall: (_) {},
);
