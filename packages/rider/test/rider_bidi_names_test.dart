import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// A name is one column for both languages, so the per-locale pick does not
/// protect it: the name has to bring its own direction. The two addresses on
/// the order screen already did; these are the names, on the order screen and on
/// the list card.
///
/// The fixtures start with a number on purpose. A pure-Latin name such as
/// `Maadi 9` renders correctly either way; what breaks in an Arabic paragraph is
/// a leading number, which is a bidi run of its own and lands at the end of the
/// line: `9 Maadi` reads as `Maadi 9` and `30 Cafe` as `Cafe 30`.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> orderScreen(WidgetTester t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        theme: brandTestTheme(),
        localizationsDelegates: RiderLocalizations.localizationsDelegates,
        supportedLocales: RiderLocalizations.supportedLocales,
        home: RiderOrderScreen(
          order: RiderOrder.fromJson(
            card(branchName: '9 Maadi', vendorAr: '30 Cafe'),
          ),
          actions: FakeActions([card()]),
          onCall: (_) {},
        ),
      ),
    );
    await t.pump();
  }

  Future<void> homeList(WidgetTester t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        theme: brandTestTheme(),
        localizationsDelegates: RiderLocalizations.localizationsDelegates,
        supportedLocales: RiderLocalizations.supportedLocales,
        home: RiderHomeScreen(
          orders: FakeOrders([
            payload([card(vendorAr: '30 Cafe')], hasActivePart: true),
          ]),
          onSignOut: () {},
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(seconds: 2));
  }

  testWidgets('a place name keeps its own order on an Arabic order screen', (
    t,
  ) async {
    await orderScreen(t);
    expect(
      t.widget<Text>(find.text('30 Cafe')).textDirection,
      TextDirection.ltr,
    );
    expect(
      t.widget<Text>(find.text('9 Maadi')).textDirection,
      TextDirection.ltr,
    );
    expect(t.widget<Text>(find.text('Mona')).textDirection, TextDirection.ltr);
    // Direction is what nobody sees when it breaks; alignment is what they see.
    // The name reads left to right and still sits against the Arabic edge.
    for (final name in ['30 Cafe', '9 Maadi', 'Mona']) {
      expect(t.widget<Text>(find.text(name)).textAlign, TextAlign.right);
    }
    // The two addresses and the phone already isolated themselves; they are
    // here so the whole line is checked in one place.
    expect(
      t.widget<Text>(find.text('9 Road 233')).textDirection,
      TextDirection.ltr,
    );
    // 582's order screen prints the customer's number above the call button,
    // so it gets the same treatment as the two addresses: its own left-to-right
    // order inside the Arabic line.
    expect(
      t.widget<Text>(find.text('+201000000002')).textDirection,
      TextDirection.ltr,
    );
  });

  testWidgets('a vendor name keeps its own order on an Arabic list card', (
    t,
  ) async {
    await homeList(t);
    final name = t.widget<Text>(find.text('30 Cafe'));
    expect(name.textDirection, TextDirection.ltr);
    expect(name.textAlign, TextAlign.right);
  });
}
