import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/fake_orders.dart';

/// The two stops of a delivery and how a rider reaches each one (0154), at
/// phone width in both languages: with a pin the button routes to the door, and
/// with no pin the same button searches the text address printed above it.
///
/// Four frames, run on every `flutter test` rather than behind a define like
/// the wave 1 goldens: four renders are cheap, and this pair of states is the
/// one that decides whether a rider can find a door at all.
void main() {
  setUpAll(loadBrandFonts);

  const branchPin = {'lat': 30.04, 'lon': 31.25};
  const customerPin = {'lat': 30.05, 'lon': 31.3};

  Future<void> frame(WidgetTester t, Locale l, Map<String, dynamic> c) =>
      pumpRider(
        t,
        RiderOrderScreen(
          order: RiderOrder.fromJson(c),
          actions: FakeActions([c]),
          onCall: (_) {},
          onOpenMaps: (_) {},
        ),
        locale: l,
        scale: 1,
        banner: false,
      );

  final cards = {
    // both stops carry a pin, so both buttons say Directions
    'pins': card(branchPin: branchPin, customerPin: customerPin),
    // no pin anywhere: both fall back to searching the address as text
    'no_pin': card(),
  };
  final locales = {'en': const Locale('en'), 'ar': const Locale('ar')};

  for (final entry in cards.entries) {
    for (final lang in locales.entries) {
      testWidgets('rider_stop_${entry.key}_${lang.key}', (t) async {
        await frame(t, lang.value, entry.value);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/rider_stop_${entry.key}_${lang.key}.png'),
        );
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}
