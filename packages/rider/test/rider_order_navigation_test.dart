import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// The two stops a rider has to reach, and what each one offers when the server
/// did or did not send a pin (0154).
void main() {
  const branchPin = {'lat': 30.04, 'lon': 31.25};
  const customerPin = {'lat': 30.05, 'lon': 31.3};

  Future<void> show(
    WidgetTester t,
    Map<String, dynamic> payload, {
    Locale locale = const Locale('en'),
    void Function(Uri link)? onOpenMaps,
    bool launcher = true,
  }) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: RiderLocalizations.localizationsDelegates,
        supportedLocales: RiderLocalizations.supportedLocales,
        home: RiderOrderScreen(
          order: RiderOrder.fromJson(payload),
          actions: FakeActions([payload]),
          onCall: (_) {},
          onOpenMaps: launcher ? onOpenMaps : null,
        ),
      ),
    );
    await t.pump();
  }

  testWidgets('each stop opens the maps app on its own pin', (t) async {
    final opened = <Uri>[];
    // Past pickup both stops are on the screen at once, and the drop-off leads:
    // before it the second stop is one dimmed row with no address to route to.
    await show(
      t,
      card(
        status: 'picked_up',
        branchPin: branchPin,
        customerPin: customerPin,
      ),
      onOpenMaps: opened.add,
    );

    // A pin is a route, not a search: the button says so at both stops.
    expect(find.text('Directions'), findsWidgets);
    expect(find.text('Find address'), findsNothing);

    await t.tap(find.text('Directions').first);
    await t.scrollUntilVisible(find.text('Directions').last, 120);
    await t.pumpAndSettle();
    await t.tap(find.text('Directions').last);

    // 582's order screen draws the pickup first, so the branch is the first
    // stop and the customer the second.
    expect(opened, [
      Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=30.040000,31.250000',
      ),
      Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=30.050000,31.300000',
      ),
    ]);
  });

  testWidgets('a stop with no pin searches its text address instead', (
    t,
  ) async {
    final opened = <Uri>[];
    await show(t, card(status: 'picked_up'), onOpenMaps: opened.add);

    // No pin anywhere, so neither stop pretends to have one, and both still
    // give the rider one tap into a maps app.
    expect(find.text('Directions'), findsNothing);
    expect(find.text('Find address'), findsWidgets);
    // The address is still on the screen as text, above the button.
    expect(find.text('9 Road 233'), findsOneWidget);
    expect(find.text('12 Street 9'), findsOneWidget);

    await t.tap(find.text('Find address').first);
    await t.scrollUntilVisible(find.text('Find address').last, 120);
    await t.pumpAndSettle();
    await t.tap(find.text('Find address').last);

    expect(opened, hasLength(2));
    expect(opened.first.path, '/maps/search/');
    expect(opened.first.queryParameters['query'], '9 Road 233');
    expect(opened.last.path, '/maps/search/');
    expect(opened.last.queryParameters['query'], '12 Street 9');
  });

  testWidgets('an address saved without a point says to call on arrival', (
    t,
  ) async {
    // the branch has its pin and the customer's door does not (0175): the card
    // says so in words, so the rider is not left to notice a search button
    const en =
        'No map point for this address. Call the customer when you arrive.';
    await show(t, card(status: 'picked_up', branchPin: branchPin));
    await t.scrollUntilVisible(find.text(en), 120);
    expect(find.text(en), findsOneWidget);

    const ar = 'العنوان ده من غير نقطة على الخريطة. اتصل بالعميل لما توصل.';
    await show(t, card(status: 'picked_up'), locale: const Locale('ar'));
    await t.scrollUntilVisible(find.text(ar), 120);
    expect(find.text(ar), findsOneWidget);
  });

  testWidgets('a stop with no pin and no address draws no button', (
    t,
  ) async {
    await show(
      t,
      card(branchAddress: null, addressLine: null),
      onOpenMaps: (_) {},
    );

    // Nothing to route to and nothing to search for: no button at all, rather
    // than one that opens an empty map.
    expect(find.text('Directions'), findsNothing);
    expect(find.text('Find address'), findsNothing);
    // The rest of the card is untouched.
    expect(find.text('Nile Grill'), findsOneWidget);
    expect(find.text('Mona'), findsOneWidget);
  });

  testWidgets('no launcher in this build, no maps button', (t) async {
    await show(
      t,
      card(branchPin: branchPin, customerPin: customerPin),
      launcher: false,
    );

    expect(find.text('Directions'), findsNothing);
    expect(find.text('Find address'), findsNothing);
    // The addresses are still readable, which is what a build with no launcher
    // can offer.
    expect(find.text('9 Road 233'), findsOneWidget);
  });

  testWidgets('a card from a server before 0154 has no pins and no error', (
    t,
  ) async {
    final payload = card(status: 'picked_up')
      ..remove('branch_location')
      ..remove('customer_location');
    final order = RiderOrder.fromJson(payload);

    expect(order.branchLocation, isNull);
    expect(order.customerLocation, isNull);
    await show(t, payload, onOpenMaps: (_) {});
    expect(find.text('Find address'), findsWidgets);
  });

  testWidgets('the Arabic screen says it in Arabic', (t) async {
    await show(
      t,
      card(
        status: 'picked_up',
        branchPin: branchPin,
        customerPin: customerPin,
      ),
      locale: const Locale('ar'),
      onOpenMaps: (_) {},
    );
    expect(find.text('الاتجاهات'), findsWidgets);
    expect(find.text('Directions'), findsNothing);
  });

  group('the pin itself', () {
    test('a complete pair of numbers is a pin', () {
      final pin = RiderPin.fromJson({'lat': 30.04, 'lon': 31.25});
      expect(pin, isNotNull);
      expect(pin!.lat, 30.04);
      expect(pin.lon, 31.25);
    });

    test('anything else is no pin, never 0,0', () {
      expect(RiderPin.fromJson(null), isNull);
      expect(RiderPin.fromJson('30.04,31.25'), isNull);
      expect(RiderPin.fromJson(<String, dynamic>{}), isNull);
      expect(RiderPin.fromJson({'lat': 30.04}), isNull);
      expect(RiderPin.fromJson({'lat': null, 'lon': 31.25}), isNull);
      expect(RiderPin.fromJson({'lat': '30.04', 'lon': '31.25'}), isNull);
    });

    test('a pin is a directions link to six decimals', () {
      final link = riderStopLink(
        pin: const RiderPin(lat: 30.0400004, lon: 31.2500004),
        address: '9 Road 233',
      );
      expect(link!.path, '/maps/dir/');
      expect(link.queryParameters['destination'], '30.040000,31.250000');
      // The pin wins over the text: a search is only for the stop with none.
      expect(link.queryParameters.containsKey('query'), isFalse);
    });

    test('a blank address is nothing to open', () {
      expect(riderStopLink(address: '   '), isNull);
      expect(riderStopLink(), isNull);
    });
  });
}
