// The take that becomes the App Review video: the real customer app, signed in
// as the seeded test customer, ordering from a shop, then the same account
// redeeming an access code and delivering that order as a rider.
//
// Nothing is faked on screen. The one leg that is not on screen is the kitchen
// accepting the order, which happens over the same RPC its dashboard calls,
// because the video has no browser in it.
import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile/main.dart' as app;
import 'package:rider/rider.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/flow_harness.dart';

const _locale = String.fromEnvironment('FLOW_LOCALE', defaultValue: 'en');

Future<void> _swipe(WidgetTester tester, String label) async {
  await waitFor(tester, find.text(label), what: '"$label" swipe');
  await beat(tester, 600);
  final bar = find.byType(AppSwipeConfirm);
  if (bar.evaluate().isNotEmpty) {
    await tester.drag(bar.first, const Offset(600, 0));
  } else {
    await tester.drag(find.text(label).first, const Offset(600, 0));
  }
  await beat(tester, 1600);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('customer orders and the rider delivers', (tester) async {
    app.main();
    if (_locale == 'ar') {
      appLocale.value = const Locale('ar');
      say('locale forced to Arabic');
    }

    await waitFor(
      tester,
      find.byType(HomeScreen),
      what: 'customer home (signed in)',
      timeout: const Duration(seconds: 120),
    );
    await beat(tester, 2600);

    final context = tester.element(find.byType(HomeScreen));
    final catalog = CatalogLocalizations.of(context);
    final cartL10n = CartLocalizations.of(context);
    final riderL10n = RiderLocalizations.of(context);

    // ---- the shop and a basket -------------------------------------------
    await tapText(tester, shopName, what: 'the shop card');
    await waitFor(tester, find.byType(VendorScreen), what: 'the menu');
    await beat(tester, 2200);

    await tapFinder(tester, find.byKey(const ValueKey('add')), what: 'the add button');
    await beat(tester, 1200);

    await tapFinder(tester, find.byType(AppCartButton), what: 'the basket');
    await waitFor(tester, find.byType(CartScreen), what: 'checkout');
    await beat(tester, 2600);

    // ---- place it ---------------------------------------------------------
    await tapFinder(
      tester,
      find.textContaining(cartL10n.placeOrderPlain),
      what: 'Place order',
    );
    await waitFor(
      tester,
      find.textContaining(cartL10n.orderPlacedTitle.replaceAll('!', '')),
      what: 'the placed state',
      timeout: const Duration(seconds: 60),
    );
    await beat(tester, 2600);

    // ---- the kitchen takes it, off camera --------------------------------
    final token = Supabase.instance.client.auth.currentSession!.accessToken;
    final parts = await latestOrderParts(token);
    await kitchenAccepts(parts);

    // ---- the tracking screen --------------------------------------------
    await tapText(tester, cartL10n.orderPlacedTrack, what: 'Track your order');
    await beat(tester, 3000);
    tester.pageBack();
    await beat(tester, 1200);

    // ---- the same account becomes a rider --------------------------------
    await tapText(tester, catalog.navProfile, what: 'the Profile tab');
    await beat(tester, 1500);
    await tapText(tester, riderL10n.riderRequestRowTitle, what: 'Deliver with Marketak');
    await beat(tester, 1800);

    final codeField = find.byType(TextField);
    await waitFor(tester, codeField, what: 'the access code field');
    await tester.enterText(codeField.first, riderCode);
    await beat(tester, 900);
    await tapText(tester, riderL10n.riderRequestCodeSubmit, what: 'Use code');
    await beat(tester, 2600);
    say('after the code: ${visibleText(tester)}');

    // the role arrives; the row that opens the rider side follows it
    for (var i = 0; i < 8; i++) {
      if (find.text(riderL10n.riderModeLabel).evaluate().isNotEmpty) break;
      if (find.text(riderL10n.riderRequestRefresh).evaluate().isNotEmpty) {
        await tapText(tester, riderL10n.riderRequestRefresh, what: 'Check again');
      }
      await beat(tester, 1200);
    }
    tester.pageBack();
    await beat(tester, 1200);

    await tapText(tester, riderL10n.riderModeLabel, what: 'Rider mode');
    await waitFor(tester, find.byType(RiderHomeScreen), what: 'the rider home');
    await beat(tester, 2600);
    say('rider home: ${visibleText(tester)}');

    // ---- the rider takes the order and moves it --------------------------
    if (find.text(riderL10n.riderShiftStart).evaluate().isNotEmpty) {
      await tapText(tester, riderL10n.riderShiftStart, what: 'Start shift');
      await beat(tester, 1800);
    }
    await tapText(tester, riderL10n.riderPoolClaim, what: 'Take this order');
    await beat(tester, 2600);

    await _swipe(tester, riderL10n.riderActionPickedUp);
    await _swipe(tester, riderL10n.riderActionOnTheWay);
    await _swipe(tester, riderL10n.riderActionDelivered);
    if (find.text(riderL10n.riderConfirm).evaluate().isNotEmpty) {
      await tapText(tester, riderL10n.riderConfirm, what: 'Confirm');
    }
    await beat(tester, 3000);
    say('finished: ${visibleText(tester)}');
  });
}
