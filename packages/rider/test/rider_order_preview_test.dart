import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// Phone frames of the order screen, English and Arabic.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> frame(
    WidgetTester t,
    Locale locale,
    String name, {
    void Function(String)? onCall,
    bool totalUnknown = false,
  }) async {
    // The WhatsApp chat beside the call, when the build has a launcher: the
    // card's two contacts, drawn from the numbers the server sent.
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    // The door the customer described (0156), in the frame's own language: the
    // floor and the flat carry a label from the app, the landmark and the note
    // are the customer's own words.
    final ar = locale.languageCode == 'ar';
    final json = card(
      totalUnknown: totalUnknown,
      addressFloor: '3',
      addressApartment: '7',
      addressLandmark: ar ? 'جنب صيدلية النور' : 'next to El Nour pharmacy',
      addressNote: ar
          ? 'الجرس مش شغال، كلّمني لما توصل.'
          : "Doorbell doesn't work, call me when you arrive.",
    );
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
          onCall: onCall,
          onOpenMaps: onCall == null ? null : (_) {},
        ),
      ),
    );
    await t.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets(
    'order English',
    (t) => frame(t, const Locale('en'), 'rider_order_en', onCall: (_) {}),
  );
  testWidgets(
    'order Arabic reads right to left',
    (t) => frame(t, const Locale('ar'), 'rider_order_ar', onCall: (_) {}),
  );

  testWidgets(
    'order English without call buttons (no launcher)',
    (t) => frame(t, const Locale('en'), 'rider_order_nocall_en'),
  );
  testWidgets(
    'order Arabic without call buttons (no launcher)',
    (t) => frame(t, const Locale('ar'), 'rider_order_nocall_ar'),
  );

  testWidgets(
    'order with the fee not yet decided English',
    (t) => frame(
      t,
      const Locale('en'),
      'rider_order_feeopen_en',
      onCall: (_) {},
      totalUnknown: true,
    ),
  );
  testWidgets(
    'order with the fee not yet decided Arabic',
    (t) => frame(
      t,
      const Locale('ar'),
      'rider_order_feeopen_ar',
      onCall: (_) {},
      totalUnknown: true,
    ),
  );
}
