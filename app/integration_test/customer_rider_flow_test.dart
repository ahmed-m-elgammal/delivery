// The take that becomes the App Review video: the real customer app, signed in
// as the seeded test customer, ordering from a shop, then the same account
// redeeming an access code and delivering that order as a rider.
//
// Nothing is faked on screen. The one leg that is not on screen is the kitchen
// accepting the order, which happens over the same RPC its dashboard calls,
// because the video has no browser in it.
import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile/features/profile/profile_wiring.dart' show appLocale;
import 'package:mobile/features/rider/rider_wiring.dart'
    show riderApproved, riderSide;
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

    // A restored session keeps the side it was on, and the English take ended
    // on the rider home, so this run can open there. This take is the
    // customer's: go back to the customer side before anything else.
    for (var i = 0; i < 40; i++) {
      if (find.byType(RiderHomeScreen).evaluate().isNotEmpty) {
        say('opened on the rider side; switching to the customer');
        await riderSide.choose(RiderSide.customer);
        break;
      }
      if (find.byType(HomeScreen).evaluate().isNotEmpty) break;
      await tester.pump(const Duration(milliseconds: 500));
    }

    await waitFor(
      tester,
      find.byType(HomeScreen),
      what: 'customer home (signed in)',
      timeout: const Duration(seconds: 120),
    );
    // Read only after the app is up: Supabase.instance throws until main() has
    // started the client, and main() is asynchronous.
    say(
      'session on this device: '
      '${Supabase.instance.client.auth.currentSession?.user.email ?? "none"}',
    );
    await beat(tester, 2600);

    final context = tester.element(find.byType(HomeScreen));
    final catalog = CatalogLocalizations.of(context);
    final cartL10n = CartLocalizations.of(context);
    final riderL10n = RiderLocalizations.of(context);

    // ---- the shop and a basket -------------------------------------------
    // Two things cover the home after a restore: the push prompt ("Order
    // updates") and the newest-offer sheet. Both close with the same word, and
    // the app can come back on any tab, so close what is open and then go Home
    // on purpose.
    for (var i = 0; i < 6; i++) {
      final close = find.text(catalog.offerClose);
      if (close.evaluate().isEmpty) break;
      await tester.tap(close.last, warnIfMissed: false);
      await tester.pump(const Duration(seconds: 1));
      say('closed an overlay; screen: ${visibleText(tester)}');
    }
    await tapText(tester, catalog.navHome, what: 'the Home tab');
    await beat(tester, 2000);
    await waitFor(
      tester,
      find.text(shopName),
      what: 'the shop on the home',
      timeout: const Duration(seconds: 40),
    );

    // Tap the card, not the word, and hit it by coordinates: the shop sits in a
    // horizontal shelf and a widget tap can land off its own hit box.
    Future<bool> tryOpen(String label, Finder target) async {
      say('trying to open the shop: $label');
      try {
        await tester.ensureVisible(target);
        await tester.pump(const Duration(milliseconds: 500));
        final rect = tester.getRect(target);
        say('$label rect: $rect');
        await tester.tapAt(rect.center);
      } catch (e) {
        say('$label failed: $e');
        return false;
      }
      await tester.pump(const Duration(seconds: 3));
      final opened = find.byType(VendorScreen).evaluate().isNotEmpty;
      say('$label opened: $opened; screen: ${visibleText(tester)}');
      return opened;
    }

    Finder cardFor(Finder of) => find.ancestor(
      of: of,
      matching: find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == 'VendorCard',
      ),
    );

    var opened = false;
    for (final entry in <String, Finder>{
      'the last card (the vertical list)': cardFor(find.text(shopName).last),
      'the first card (the shelf)': cardFor(find.text(shopName).first),
      'the last word': find.text(shopName).last,
    }.entries) {
      if (entry.value.evaluate().isEmpty) {
        say('no target for ${entry.key}');
        continue;
      }
      opened = await tryOpen(entry.key, entry.value);
      if (opened) break;
    }
    if (!opened) {
      say('could not open the shop; screen: ${visibleText(tester)}');
      fail('could not open the shop');
    }
    await waitFor(
      tester,
      find.byType(VendorScreen),
      what: 'the menu',
      timeout: const Duration(seconds: 30),
    );
    await beat(tester, 2200);
    say('menu up: ${visibleText(tester)}');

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
    // Back from tracking lands on the shop, not the home: the cart was opened
    // from the menu and tracking replaced it. Pop until the tabs are back.
    for (var i = 0; i < 5; i++) {
      if (find.text(catalog.navProfile).evaluate().isNotEmpty) break;
      await tester.pageBack();
      await beat(tester, 1200);
      say('popped back; screen: ${visibleText(tester)}');
    }

    // ---- the same account becomes a rider --------------------------------
    await tapText(tester, catalog.navProfile, what: 'the Profile tab');
    await beat(tester, 1500);

    // The first take turns this account into a rider with a code; a second take
    // in the same account finds the row already gone and goes straight to the
    // rider side, which is the same app in the other language.
    if (find.text(riderL10n.riderRequestRowTitle).evaluate().isNotEmpty &&
        find.text(riderL10n.riderModeLabel).evaluate().isEmpty) {
      await tapText(tester, riderL10n.riderRequestRowTitle, what: 'Deliver with Marketak');
      await beat(tester, 1800);
      final codeField = find.byType(TextField);
      await waitFor(tester, codeField, what: 'the access code field');
      await tester.enterText(codeField.first, riderCode);
      await beat(tester, 900);
      await tapText(tester, riderL10n.riderRequestCodeSubmit, what: 'Use code');
      await beat(tester, 3000);
      say('after the code: ${visibleText(tester)}');
      await tester.pageBack();
      await beat(tester, 1500);
    } else {
      say('already a rider on this account, skipping the code');
    }

    // the role is a row on the account, so the row that opens the rider side
    // follows it on the next read of the profile
    await waitFor(
      tester,
      find.text(riderL10n.riderModeLabel),
      what: 'the Rider mode row',
      timeout: const Duration(seconds: 40),
    );
    say('before the rider tap: approved=${riderApproved.value}, '
        'side=${riderSide.value}, '
        'gates=${find.byType(RoleGate).evaluate().length}');
    await tapRow(tester, riderL10n.riderModeLabel, what: 'Rider mode');
    for (var i = 0;
        i < 20 && find.byType(RiderHomeScreen).evaluate().isEmpty;
        i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    // Three ways in, each one logged, because a tap that does nothing says
    // nothing: the row's own gesture, the row again after a role re-read, then
    // the same call the row makes.
    for (var attempt = 1;
        attempt <= 3 && find.byType(RiderHomeScreen).evaluate().isEmpty;
        attempt++) {
      say('attempt $attempt: no rider home; approved=${riderApproved.value}, '
          'side=${riderSide.value}, '
          'gates=${find.byType(RoleGate).evaluate().length}; '
          'screen: ${visibleText(tester)}');
      if (find.text(catalog.offerClose).evaluate().isNotEmpty) {
        // the push prompt can hold a barrier over the tabs, and a barrier eats
        // every tap that lands on it
        await tester.tap(find.text(catalog.offerClose).last, warnIfMissed: false);
        await beat(tester, 1200);
      }
      if (attempt == 1) {
        await tester.tap(find.text(riderL10n.riderModeLabel).hitTestable().last,
            warnIfMissed: true);
        await beat(tester, 1500);
      } else {
        // a remembered role answer can be stale: a resume asks the backend
        tester.binding
            .handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await beat(tester, 3000);
        say('after the resume: approved=${riderApproved.value}, '
            'side=${riderSide.value}');
        if (attempt == 2) {
          await tapRow(tester, riderL10n.riderModeLabel,
              what: 'Rider mode again');
        } else {
          await riderSide.choose(RiderSide.rider);
        }
        await beat(tester, 1500);
      }
    }
    await waitFor(tester, find.byType(RiderHomeScreen), what: 'the rider home');
    await beat(tester, 2600);
    say('rider home: ${visibleText(tester)}');

    // ---- the rider takes the order and moves it --------------------------
    if (find.text(riderL10n.riderShiftStart).evaluate().isNotEmpty) {
      await tapText(tester, riderL10n.riderShiftStart, what: 'Start shift');
      await beat(tester, 1800);
    } else if (find.text(riderL10n.riderOnline).evaluate().isNotEmpty) {
      // already on shift: the pill says so, nothing to press
      say('already online');
      await beat(tester, 1200);
    } else if (find.text(riderL10n.riderOffline).evaluate().isNotEmpty) {
      // a shift left open by an earlier take comes back Offline, with no
      // Start shift to press and no pool to claim from: the pill is the switch
      await tapText(tester, riderL10n.riderOffline, what: 'the offline pill');
      await beat(tester, 2200);
      say('after the pill: ${visibleText(tester)}');
    }
    // going on shift can land the location sheet over the pool, and a sheet
    // over the claim button eats the tap
    for (var i = 0; i < 4; i++) {
      final cont = find.text(riderL10n.riderLocationSheetContinue);
      if (cont.evaluate().isEmpty) break;
      await tester.tap(cont.last, warnIfMissed: false);
      await beat(tester, 1400);
      say('dismissed the location sheet; screen: ${visibleText(tester)}');
    }

    // the claim button carries the order id in its key, so this taps the
    // button itself rather than any text that happens to read the same
    final claim = find.byWidgetPredicate(
      (w) => w.key?.toString().contains('rider_pool_claim') ?? false,
    );
    await waitFor(tester, claim, what: 'the claim button');
    await tester.ensureVisible(claim.first);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(tester.getCenter(claim.first));
    await beat(tester, 3000);
    say('after the claim: ${visibleText(tester)}');
    if (find
        .byWidgetPredicate(
          (w) => w.key?.toString().contains('rider_pool_at_cap') ?? false,
        )
        .evaluate()
        .isNotEmpty) {
      say('the rider is at the active-claim cap, so the claim button is off');
    }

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
