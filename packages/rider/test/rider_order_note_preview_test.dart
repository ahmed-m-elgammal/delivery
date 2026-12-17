import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// The rider's order card with the customer's note for the whole order (0234).
///
/// 0232 gave an order one note of its own and no rider screen read it, so the
/// rider met the customer at the door without knowing what was asked for. The
/// card now carries it beside the two notes it already had: the door note on
/// the address and each line's own note. These frames pin all three together,
/// so a later change cannot quietly drop one of them.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> frame(
    WidgetTester t,
    Locale locale,
    String name, {
    required String note,
  }) async {
    // tall enough to hold the whole card: the note is the last block on it
    t.view.physicalSize = const Size(1170, 3900);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    final ar = locale.languageCode == 'ar';
    final json = card(
      addressFloor: '3',
      addressApartment: '7',
      addressLandmark: ar ? 'جنب صيدلية النور' : 'next to El Nour pharmacy',
      addressNote: ar
          ? 'الجرس مش شغال، كلّمني لما توصل.'
          : "Doorbell doesn't work, call me when you arrive.",
    );
    json['note'] = note;
    (json['lines'] as List).add({
      'name_ar': 'أرز',
      'name_en': 'Rice',
      'variant_ar': 'كبير',
      'variant_en': 'Large',
      'note': 'no onions',
      'quantity': 1,
    });
    await t.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...RiderLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: RiderLocalizations.supportedLocales,
        home: RiderOrderScreen(
          order: RiderOrder.fromJson(json),
          actions: FakeActions([card()]),
          onCall: (_) {},
          onOpenMaps: (_) {},
        ),
      ),
    );
    await t.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('order with the customer note English', (t) async {
    await frame(
      t,
      const Locale('en'),
      'rider_order_note_en',
      note: 'Please ring twice, the lift is broken.',
    );
  });

  testWidgets('order with the customer note Arabic', (t) async {
    await frame(
      t,
      const Locale('ar'),
      'rider_order_note_ar',
      note: 'خبط مرتين، الأسانسير بايظ.',
    );
  });
}
