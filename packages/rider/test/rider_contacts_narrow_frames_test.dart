import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/fake_orders.dart';

/// The narrowest phone the app supports, at the largest text scale it designs
/// for, with every control a stop can carry: the route, the call and the
/// WhatsApp chat.
///
/// The frames that already cover 320 pass no launcher, so they draw the card
/// with no contact controls at all and could never catch a row that runs out of
/// room. This one is the case that did: a third control squeezed the filled
/// button until "Find address" read "Find addre" and the Arabic lost its last
/// word. Four frames, on every `flutter test`.
void main() {
  setUpAll(loadBrandFonts);

  const branchPin = {'lat': 30.04, 'lon': 31.25};
  const customerPin = {'lat': 30.05, 'lon': 31.3};

  Future<void> frame(WidgetTester t, Locale locale) async {
    final ar = locale.languageCode == 'ar';
    final json = card(
      branchPin: branchPin,
      customerPin: customerPin,
      addressFloor: '3',
      addressApartment: '7',
      addressLandmark: ar ? 'جنب صيدلية النور' : 'next to El Nour pharmacy',
      addressNote: ar
          ? 'الجرس مش شغال، كلّمني لما توصل.'
          : "Doorbell doesn't work, call me when you arrive.",
    );
    await pumpRider(
      t,
      RiderOrderScreen(
        order: RiderOrder.fromJson(json),
        actions: FakeActions([json]),
        onCall: (_) {},
        onOpenMaps: (_) {},
      ),
      locale: locale,
      scale: 1.3,
      width: 320,
      height: 1000,
      banner: false,
    );
    // A row that does not fit throws an overflow in debug, and a label that
    // does not fit is silently cut: the frame is the evidence for the second,
    // this is the evidence for the first.
    expect(t.takeException(), isNull);
  }

  for (final locale in const [Locale('en'), Locale('ar')]) {
    testWidgets('rider_contacts_320_${locale.languageCode}', (t) async {
      await frame(t, locale);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/rider_contacts_320_${locale.languageCode}.png',
        ),
      );
    });
  }
}
