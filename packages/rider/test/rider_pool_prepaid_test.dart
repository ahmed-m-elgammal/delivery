import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/fake_pool.dart';

/// The pool card is the last place a rider sees money before he takes an
/// order, so a paid order has to look paid there too. The server sends
/// collects_at_door on rider_pool_json and zeroes cash_piasters for the same
/// reason it does on the card: a zero is still an amount on the one line whose
/// whole job is to say what the job pays.
void main() {
  setUpAll(loadBrandFonts);

  /// An offer as the server now sends it for a wallet order: paid, nothing at
  /// the door, cash figure zeroed.
  Map<String, dynamic> prepaidOffer() => poolCard()
    ..['collects_at_door'] = false
    ..['payment_method'] = 'wallet'
    ..['cash_piasters'] = 0;

  Widget section(Map<String, dynamic> card) => Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: RiderPoolSection(
        pool: FakePool([
          poolPayload(orders: [card]),
        ]),
        onClaimed: () async {},
      ),
    ),
  );

  group('the flag on an offer', () {
    test('an explicit false is prepaid', () {
      expect(RiderPoolOrder.fromJson(prepaidOffer()).collectsAtDoor, isFalse);
    });

    test('an absent field is cash, so an older server cannot hide a figure', () {
      final json = poolCard()..remove('collects_at_door');
      expect(RiderPoolOrder.fromJson(json).collectsAtDoor, isTrue);
    });

    test('a null field is cash too', () {
      final json = poolCard()..['collects_at_door'] = null;
      expect(RiderPoolOrder.fromJson(json).collectsAtDoor, isTrue);
    });
  });

  testWidgets('a paid offer shows no figure and no fee note', (t) async {
    await pumpRider(
      t,
      section(prepaidOffer()),
      locale: const Locale('en'),
      banner: false,
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('rider_pool_paid_o1')), findsOneWidget);
    expect(find.byKey(const Key('rider_pool_cash_o1')), findsNothing);
    expect(find.textContaining('EGP'), findsNothing);
    expect(find.textContaining('Delivery fee'), findsNothing);
  });

  testWidgets('a cash offer keeps its figure and its fee note', (t) async {
    await pumpRider(
      t,
      section(poolCard()),
      locale: const Locale('en'),
      banner: false,
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('rider_pool_cash_o1')), findsOneWidget);
    expect(find.byKey(const Key('rider_pool_paid_o1')), findsNothing);
    expect(find.textContaining('EGP'), findsWidgets);
  });

  testWidgets('frames: a paid offer and a cash one, both languages', (
    t,
  ) async {
    for (final locale in const [Locale('en'), Locale('ar')]) {
      final code = locale.languageCode;
      for (final entry in {'prepaid': prepaidOffer(), 'cash': poolCard()}.entries) {
        await pumpRider(
          t,
          section(entry.value),
          locale: locale,
          banner: false,
        );
        await t.pumpAndSettle();
        await expectLater(
          find.byType(RiderPoolSection),
          matchesGoldenFile(
            'goldens/rider_pool_offer_${entry.key}_$code.png',
          ),
        );
        await t.pumpWidget(const SizedBox());
      }
    }
  });
}
