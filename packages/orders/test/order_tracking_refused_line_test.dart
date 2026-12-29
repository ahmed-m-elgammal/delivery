import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'order_tracking_refused_line_support.dart';
import 'order_tracking_screen_support.dart';

/// The one line that says what is not coming (Ali, 30 Dec 2026).
///
/// The screen itself is untouched: this line is added under the tracker and
/// above the money card, and drawn only when a part is refused or rejected. So
/// these tests are about that line on the screen - what it says happened, who
/// it names - and about it staying off an order with nothing refused.
void main() {
  // the current step's dot breathes and never settles, which is why every
  // tracking screen test turns motion off
  setUpAll(AppMotion.turnOffForTests);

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
    expect(find.textContaining('refused your'), findsNothing);
    expect(find.textContaining('coming'), findsNothing);
    final l10n = await enLocalizations();
    expect(find.text(l10n.stepPlaced), findsWidgets);
  });

  testWidgets('a shop that said no is named on the screen', (tester) async {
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
        "Al Nour Market didn't accept. That part is off your order.",
      ),
      findsOneWidget,
    );
  });

  testWidgets('two shops are named on one line', (tester) async {
    await pumpScreen(
      tester,
      ScreenRepository(
        detailOf([
          rejectedShop('Al Nour Market'),
          rejectedShop('Rokna Cafe'),
          shop('Pizza Corner', codes: ['placed']),
        ]),
      ),
      // three bags put the line below the fold of the default viewport, and
      // the body builds lazily, so this case needs a taller screen to see it
      size: const Size(390, 2000),
    );

    expect(
      find.text(
        "Al Nour Market and Rokna Cafe didn't accept. "
        'Those parts are off your order.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('the customer\'s own refusal is never blamed on the shop', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      ScreenRepository(
        detailOf([
          refusedShop('Rokna Cafe'),
          shop('Pizza Corner', codes: ['placed']),
        ]),
      ),
    );

    expect(find.text('You refused delivery from Rokna Cafe.'), findsOneWidget);
    expect(find.textContaining("didn't accept"), findsNothing);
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
      find.text(l10n.partRefusedReason(l10n.refusalReasonChangedMind)),
      findsOneWidget,
    );
    expect(
      find.text(l10n.partRefusedCharged(l10n.moneyAmount('80', l10n.currencyEgp))),
      findsOneWidget,
    );
    // the line is drawn once, and carries no number
    expect(find.text('You refused delivery from Rokna Cafe.'), findsOneWidget);
    expect(find.textContaining('EGP is off'), findsNothing);
  });

  testWidgets('Arabic draws the customer refusal in the app\'s own words', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      ScreenRepository(
        detailOf([
          refusedShop('روكنا كافيه'),
          shop('بيتزا كورنر', codes: ['placed']),
        ]),
      ),
      locale: const Locale('ar'),
    );

    expect(find.text('رفضت استلام الطلب من روكنا كافيه.'), findsOneWidget);
  });

  testWidgets('Arabic names two shops that refused, joined the Arabic way', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      ScreenRepository(
        detailOf([
          rejectedShop('روكنا كافيه'),
          rejectedShop('بيتزا كورنر'),
          shop('جرين جروسر', codes: ['placed']),
        ]),
      ),
      locale: const Locale('ar'),
      size: const Size(390, 2000),
    );

    expect(
      find.text(
        'روكنا كافيه وبيتزا كورنر مقبلوش. '
        'الطلبات دي اتشالت من إجمالي طلبك.',
      ),
      findsOneWidget,
    );
  });
}
