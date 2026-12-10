import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// The order screen's hierarchy (Ali's review, 9 Dec): the number and the
/// restaurant are the hero, the bag sits in the pickup card, and the drop-off
/// stays shut until the food is in the rider's hand.
void main() {
  const branchPin = {'lat': 30.04, 'lon': 31.25};
  const customerPin = {'lat': 30.05, 'lon': 31.3};

  Future<void> show(
    WidgetTester t, {
    String status = 'ready',
    Locale locale = const Locale('en'),
    Map<String, dynamic>? branch,
    Map<String, dynamic>? customer,
    String? floor,
    String? flat,
    String? landmark,
    void Function(String)? onCall,
    void Function(Uri)? onOpenMaps,
    Size size = const Size(1170, 2532),
    double ratio = 3.0,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = ratio;
    addTearDown(t.view.reset);
    final payload = card(
      status: status,
      branchPin: branch,
      customerPin: customer,
      addressFloor: floor,
      addressApartment: flat,
      addressLandmark: landmark,
    );
    await t.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: RiderLocalizations.localizationsDelegates,
        supportedLocales: RiderLocalizations.supportedLocales,
        home: RiderOrderScreen(
          order: RiderOrder.fromJson(payload),
          actions: FakeActions([payload]),
          onCall: onCall,
          onOpenMaps: onOpenMaps,
        ),
      ),
    );
    await t.pump();
  }

  testWidgets('the number and the restaurant are the hero', (t) async {
    await show(t, branch: branchPin, customer: customerPin);
    // The number is the largest line on the screen: it is what a counter reads
    // off the phone.
    final number = t.widget<Text>(find.text('MK-4821'));
    final restaurant = t.widget<Text>(find.text('Nile Grill'));
    expect(
      number.style!.fontSize,
      greaterThan(restaurant.style!.fontSize!),
      reason: 'the order number must outrank the restaurant',
    );
    expect(find.text('Nile Grill'), findsOneWidget);
  });

  testWidgets('the distance between the stops rides beside the number', (
    t,
  ) async {
    await show(t, branch: branchPin, customer: customerPin);
    // 0.01° of latitude and 0.05° of longitude at Cairo's parallel: about
    // 4.94 km of straight line.
    expect(find.text('4.9 km'), findsOneWidget);
  });

  testWidgets('no pins, no distance: the chip is not drawn on a guess', (
    t,
  ) async {
    await show(t);
    expect(find.byType(StopDistanceChip), findsNothing);
  });

  testWidgets('one pin is not enough either', (t) async {
    await show(t, branch: branchPin);
    expect(find.byType(StopDistanceChip), findsNothing);
  });

  testWidgets('the bag sits in the pickup card, above the drop-off', (
    t,
  ) async {
    await show(t);
    final pickupCard = find.ancestor(
      of: find.text('Pick up from'),
      matching: find.byType(AppCard),
    );
    expect(pickupCard, findsOneWidget);
    // The items are inside that same card: the bag check happens at the
    // counter, not below the drop-off and under the pinned action.
    expect(
      find.descendant(of: pickupCard, matching: find.text('Items')),
      findsOneWidget,
    );
    expect(
      t.getRect(find.text('Items')).top,
      lessThan(t.getRect(find.text('Deliver to')).top),
    );
  });

  testWidgets('before pickup the drop-off is shut: no address, no number', (
    t,
  ) async {
    final dialed = <String>[];
    await show(
      t,
      floor: '3',
      flat: '7',
      landmark: 'next to El Nour pharmacy',
      onCall: dialed.add,
    );
    expect(find.text('Mona'), findsOneWidget);
    // The four parts of the door (0156) are shut with the address.
    expect(find.textContaining('next to El Nour pharmacy'), findsNothing);
    expect(find.text('Address and phone show after pickup'), findsOneWidget);
    expect(find.text('12 Street 9'), findsNothing);
    expect(find.text('+201000000002'), findsNothing);
    expect(find.text('Directions'), findsNothing);
    // The number is behind the one button that can reach it. The row sits
    // below the fold on a tall card, so it is scrolled to first.
    final call = find.widgetWithIcon(AppIconButton, Icons.call_rounded);
    await t.scrollUntilVisible(call, 120);
    await t.pumpAndSettle();
    await t.tap(call);
    expect(dialed, ['+201000000002']);
  });

  testWidgets('after pickup it opens into the full block', (t) async {
    await show(
      t,
      status: 'picked_up',
      customer: customerPin,
      floor: '3',
      flat: '7',
      landmark: 'next to El Nour pharmacy',
      onOpenMaps: (_) {},
    );
    expect(find.text('Mona'), findsOneWidget);
    expect(find.text('12 Street 9'), findsOneWidget);
    // And they come back with it, on one line, the way it is said at a door.
    expect(
      find.text('Floor 3 · Flat 7 · next to El Nour pharmacy'),
      findsOneWidget,
    );
    expect(find.text('Address and phone show after pickup'), findsNothing);
    expect(find.text('Directions'), findsOneWidget);
    // Masked here too: the number never becomes text on the screen.
    expect(find.text('+201000000002'), findsNothing);
  });

  testWidgets('the drop-off stays open once the bag is on the way', (
    t,
  ) async {
    await show(t, status: 'on_the_way');
    expect(find.text('12 Street 9'), findsOneWidget);
  });

  testWidgets('after pickup the drop-off leads the cards', (t) async {
    await show(t, status: 'picked_up');
    // The shop is behind him: the door is what is left to do, so it comes
    // before the pickup he has already made.
    expect(
      t.getRect(find.text('Deliver to')).top,
      lessThan(t.getRect(find.text('Pick up from')).top),
    );
  });

  testWidgets('the hierarchy holds at 320 in both languages', (t) async {
    for (final locale in const [Locale('en'), Locale('ar')]) {
      await show(
        t,
        locale: locale,
        branch: branchPin,
        customer: customerPin,
        size: const Size(320, 720),
        ratio: 1,
      );
      // A render overflow throws into the test; nothing else may either.
      expect(t.takeException(), isNull, reason: '$locale');
      expect(find.text('MK-4821'), findsOneWidget, reason: '$locale');
      await t.pumpWidget(const SizedBox());
    }
  });
}
