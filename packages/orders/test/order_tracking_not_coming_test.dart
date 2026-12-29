import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';

import 'order_tracking_screen_support.dart';

/// The "Not coming" block on the tracking screen (Ali, 29 Dec 2026).
///
/// The screen itself is untouched: this block is added under the bag cards and
/// the journey, and drawn only when a part is refused or rejected. So these
/// tests are about the block - who it names, what it says happened, and what it
/// says about the money - and about it staying off an order with nothing
/// refused.
void main() {
  // the current step's dot breathes and never settles, which is why every
  // tracking screen test turns motion off
  setUpAll(AppMotion.turnOffForTests);

  // a shop that said no, with no decision row: a rejection writes an event and
  // nothing else (0212 only writes a decision for a refusal at the door)
  OrderPartTracking rejectedShop() =>
      partOf('Rokna Cafe', ['placed', 'rejected']);

  // a refusal at the door, with the decision row that carries the reason and
  // what the customer was charged
  OrderPartTracking refusedShop({int chargedFood = 0, int chargedFee = 0}) {
    final base = partOf('Rokna Cafe', ['placed', 'accepted', 'refused']);
    return OrderPartTracking(
      vendorNameEn: base.vendorNameEn,
      vendorNameAr: base.vendorNameAr,
      itemCount: base.itemCount,
      totalPiasters: base.totalPiasters,
      flow: base.flow,
      autoConfirm: base.autoConfirm,
      events: base.events,
      refusal: OrderPartRefusal(
        reasonCode: 'wrong_item',
        foodPiasters: 8000,
        feePiasters: 2500,
        payerFood: chargedFood > 0 ? 'customer' : 'vendor',
        payerFee: chargedFee > 0 ? 'customer' : 'vendor',
      ),
    );
  }

  testWidgets('an order with nothing refused draws no block', (tester) async {
    final l10n = await enLocalizations();
    await pumpScreen(
      tester,
      ScreenRepository(
        detailOf([
          partOf('Pizza Corner', ['placed']),
        ]),
      ),
    );

    expect(find.text(l10n.trackingNotComing), findsNothing);
    // and the screen is still the screen: the headline is where it always was
    expect(find.text(l10n.stepPlaced), findsWidgets);
  });

  testWidgets('a shop that said no is named in the block', (tester) async {
    final l10n = await enLocalizations();
    await pumpScreen(
      tester,
      ScreenRepository(
        detailOf([
          rejectedShop(),
          partOf('Pizza Corner', ['placed']),
        ]),
      ),
    );

    expect(find.text(l10n.trackingNotComing), findsOneWidget);
    expect(find.text('Rokna Cafe'), findsWidgets);
    // a rejection has no decision row, so it takes the plain money sentence
    expect(find.text(l10n.partNotComingMoney), findsOneWidget);
    // the headline is still drawn: this change adds, it does not restructure
    expect(find.text(l10n.stepPlaced), findsWidgets);
  });

  testWidgets('a refusal with no charge says so, and nothing else', (
    tester,
  ) async {
    final l10n = await enLocalizations();
    await pumpScreen(
      tester,
      ScreenRepository(
        detailOf([
          refusedShop(),
          partOf('Pizza Corner', ['placed']),
        ]),
      ),
    );

    expect(
      find.text(l10n.partRefusedReason(l10n.refusalReasonWrongItem)),
      findsOneWidget,
    );
    expect(find.text(l10n.partRefusedNoCharge), findsOneWidget);
    // the block adds the money sentence and stops there: nothing was charged,
    // so the part is off the total, and the charge-stays line is never drawn
    expect(find.text(l10n.partNotComingMoney), findsOneWidget);
    expect(find.text(l10n.partNotComingChargeStays), findsNothing);
  });

  testWidgets('a charged refusal keeps the charge, and never says the part is '
      'off the total', (tester) async {
    final l10n = await enLocalizations();
    await pumpScreen(
      tester,
      ScreenRepository(
        detailOf([
          refusedShop(chargedFood: 8000),
          partOf('Pizza Corner', ['placed']),
        ]),
      ),
    );

    expect(find.text(l10n.partRefusedCharged('80 EGP')), findsOneWidget);
    expect(find.text(l10n.partNotComingChargeStays), findsOneWidget);
    // the contradiction the reviewer found: charged, and described as off the
    // total in the next line
    expect(find.text(l10n.partNotComingMoney), findsNothing);
  });

  testWidgets('Arabic draws the block in the app\'s own words', (tester) async {
    final ar = await OrdersLocalizations.delegate.load(const Locale('ar'));
    await pumpScreen(
      tester,
      ScreenRepository(
        detailOf([
          refusedShop(chargedFood: 8000),
          partOf('Pizza Corner', ['placed']),
        ]),
      ),
      locale: const Locale('ar'),
    );

    expect(find.text(ar.trackingNotComing), findsOneWidget);
    expect(find.text(ar.partNotComingChargeStays), findsOneWidget);
    expect(
      find.text(ar.partRefusedReason(ar.refusalReasonWrongItem)),
      findsOneWidget,
    );
  });
}
