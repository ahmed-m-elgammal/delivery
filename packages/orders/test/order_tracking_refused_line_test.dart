import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

import 'order_tracking_screen_support.dart';

/// The one line that says what is not coming (Ali, 30 Dec 2026).
///
/// The screen itself is untouched: this line is added under the tracker and
/// above the money card, and drawn only when a part is refused or rejected. So
/// these tests are about that line - who it names and what it takes off - about
/// it staying off an order with nothing refused, and about the part card
/// keeping the sentences it already owns.
void main() {
  // the current step's dot breathes and never settles, which is why every
  // tracking screen test turns motion off
  setUpAll(AppMotion.turnOffForTests);

  OrderPartTracking shop(
    String name, {
    required List<String> codes,
    int total = 1000,
    OrderPartRefusal? refusal,
  }) => OrderPartTracking(
    vendorNameEn: name,
    vendorNameAr: name,
    itemCount: 1,
    totalPiasters: total,
    flow: deliveryFlow,
    acceptedAt: codes.contains('accepted')
        ? DateTime(2025, 12, 3, 20, 1)
        : null,
    events: [
      for (var i = 0; i < codes.length; i++)
        OrderStepEvent(
          code: codes[i],
          at: DateTime.now().add(Duration(seconds: i)),
        ),
    ],
    refusal: refusal,
  );

  // a shop that said no, with no decision row: a rejection writes an event and
  // nothing else (0212 only writes a decision for a refusal at the door)
  OrderPartTracking rejectedShop(String name, {int total = 12000}) =>
      shop(name, codes: ['placed', 'rejected'], total: total);

  // a refusal at the door, with the decision row that carries the reason and
  // what the customer was charged
  OrderPartTracking refusedShop(
    String name, {
    int total = 12000,
    int chargedFood = 0,
  }) => shop(
    name,
    codes: ['placed', 'accepted', 'refused'],
    total: total,
    refusal: OrderPartRefusal(
      reasonCode: 'wrong_item',
      foodPiasters: 8000,
      feePiasters: 2500,
      payerFood: chargedFood > 0 ? 'customer' : 'vendor',
      payerFee: 'vendor',
    ),
  );

  String egp(OrdersLocalizations l10n, String languageCode, int piasters) =>
      l10n.moneyAmount(
        AppNumberFormat.egpFromPiasters(piasters, languageCode),
        l10n.currencyEgp,
      );

  testWidgets('an order with nothing refused draws no line', (tester) async {
    await pumpScreen(
      tester,
      ScreenRepository(
        detailOf([
          shop('Pizza Corner', codes: ['placed']),
        ]),
      ),
    );

    expect(find.textContaining("didn't accept"), findsNothing);
    // and the screen is still the screen: the headline is where it always was
    final l10n = await enLocalizations();
    expect(find.text(l10n.stepPlaced), findsWidgets);
  });

  testWidgets('one shop that said no is named, with what it takes off', (
    tester,
  ) async {
    final l10n = await enLocalizations();
    await pumpScreen(
      tester,
      ScreenRepository(
        detailOf([
          rejectedShop('Al Nour Market'),
          shop('Pizza Corner', codes: ['placed']),
        ]),
      ),
    );

    expect(
      find.text(
        l10n.trackingRefusedLineOne(
          'Al Nour Market',
          egp(l10n, 'en', 12000),
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('two shops are named, and their money is added', (tester) async {
    final l10n = await enLocalizations();
    await pumpScreen(
      tester,
      ScreenRepository(
        detailOf([
          rejectedShop('Al Nour Market'),
          refusedShop('Rokna Cafe', total: 5000),
          shop('Pizza Corner', codes: ['placed']),
        ]),
      ),
    );

    // 120 + 50, the parts' own items_total added and nothing else
    expect(
      find.text(
        l10n.trackingRefusedLineMany(
          'Al Nour Market and Rokna Cafe',
          egp(l10n, 'en', 17000),
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('three shops read as a list, still one line', (tester) async {
    final l10n = await enLocalizations();
    await pumpScreen(
      tester,
      ScreenRepository(
        detailOf([
          rejectedShop('Al Nour Market', total: 1000),
          rejectedShop('Rokna Cafe', total: 2000),
          rejectedShop('Pizza Corner', total: 3000),
          shop('Green Grocer', codes: ['placed']),
        ]),
      ),
      // four bags put the line below the fold of the default viewport, and the
      // body builds lazily, so this case needs a taller screen to see it
      size: const Size(390, 2600),
    );

    expect(
      find.text(
        l10n.trackingRefusedLineMany(
          'Al Nour Market, Rokna Cafe and Pizza Corner',
          egp(l10n, 'en', 6000),
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the card keeps the reason and the charge, the line adds no copy', (
    tester,
  ) async {
    final l10n = await enLocalizations();
    await pumpScreen(
      tester,
      ScreenRepository(
        detailOf([
          refusedShop('Rokna Cafe', chargedFood: 8000),
          shop('Pizza Corner', codes: ['placed']),
        ]),
      ),
    );

    // the card still owns both sentences, and still says each one once
    expect(
      find.text(l10n.partRefusedReason(l10n.refusalReasonWrongItem)),
      findsOneWidget,
    );
    expect(find.text(l10n.partRefusedCharged(egp(l10n, 'en', 8000))), findsOneWidget);
    // and the line is drawn once, naming the shop and what came off
    expect(
      find.text(
        l10n.trackingRefusedLineOne('Rokna Cafe', egp(l10n, 'en', 12000)),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Arabic names the shop, says it did not accept, gives the '
      'amount', (tester) async {
    final ar = await OrdersLocalizations.delegate.load(const Locale('ar'));
    await pumpScreen(
      tester,
      ScreenRepository(
        detailOf([
          rejectedShop('روكنا كافيه'),
          shop('بيتزا كورنر', codes: ['placed']),
        ]),
      ),
      locale: const Locale('ar'),
    );

    expect(
      find.text(
        ar.trackingRefusedLineOne('روكنا كافيه', egp(ar, 'ar', 12000)),
      ),
      findsOneWidget,
    );
  });
}
