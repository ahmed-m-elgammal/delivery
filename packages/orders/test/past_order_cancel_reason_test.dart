import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

/// The cancel reason on a past order (0082, Ali 62064739): the text an admin
/// typed in admin_cancel_order now reaches the customer. It is free text, not
/// a localized string, so each frame uses a reason typed in that frame's own
/// language - a reason typed in Arabic reads Arabic to an English customer,
/// which is the point of keeping it verbatim.
PastOrderSummary _order({
  required String vendorEn,
  required String vendorAr,
  required String statusCode,
  String? cancelReason,
}) => PastOrderSummary(
  vendorNameEn: vendorEn,
  vendorNameAr: vendorAr,
  date: DateTime(2025, 12, 3),
  itemCount: 2,
  totalPiasters: 9500,
  statusCode: statusCode,
  cancelReason: cancelReason,
  // a recorded variant, so the card's Order again action is live in the frame
  lines: const [ReorderLine(vendorId: 'v1', variantId: 'var1', quantity: 1)],
);

void main() {
  setUpAll(loadBrandFonts);

  Future<void> pump(WidgetTester tester, Locale locale, List<PastOrderSummary> orders) async {
    tester.view.physicalSize = const Size(1170, 1500);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...OrdersLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: OrdersLocalizations.supportedLocales,
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              for (final order in orders)
                PastOrderCard(order: order, onOrderAgain: (_) {}),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
  }

  const reasonAr = 'العميل اتصل وغيّر العنوان بعد الطلب';
  const reasonEn = 'Customer called: address changed after ordering';

  testWidgets('the reason shows on a cancelled order and not on a delivered one', (tester) async {
    await pump(tester, const Locale('en'), [
      _order(
        vendorEn: 'Abu Tarek Restaurant',
        vendorAr: 'مطعم أبو طارق',
        statusCode: 'cancelled',
        cancelReason: reasonEn,
      ),
      _order(
        vendorEn: 'Zaghloul Market',
        vendorAr: 'زغلول ماركت',
        statusCode: 'delivered',
      ),
    ]);
    expect(find.text(reasonEn), findsOneWidget);
    expect(find.byType(PastOrderCard), findsNWidgets(2));
  });

  testWidgets('a cancelled order with no reason prints no empty line', (tester) async {
    await pump(tester, const Locale('ar'), [
      _order(
        vendorEn: 'Abu Tarek Restaurant',
        vendorAr: 'مطعم أبو طارق',
        statusCode: 'cancelled',
      ),
    ]);
    expect(find.text(reasonAr), findsNothing);
    expect(find.byType(PastOrderCard), findsOneWidget);
  });

  Future<void> frame(WidgetTester tester, Locale locale, String name) async {
    await pump(tester, locale, [
      _order(
        vendorEn: 'Abu Tarek Restaurant',
        vendorAr: 'مطعم أبو طارق',
        statusCode: 'cancelled',
        cancelReason: locale.languageCode == 'ar' ? reasonAr : reasonEn,
      ),
      // cancelled with no reason: the customer's own cancel sends none
      _order(
        vendorEn: 'Zaghloul Market',
        vendorAr: 'زغلول ماركت',
        statusCode: 'cancelled',
      ),
      _order(
        vendorEn: 'Nour Bakery',
        vendorAr: 'مخبز نور',
        statusCode: 'delivered',
      ),
    ]);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/past_cancel_reason_$name.png'),
    );
  }

  testWidgets('past order cancel reason Arabic', (t) => frame(t, const Locale('ar'), 'ar'));
  testWidgets('past order cancel reason English', (t) => frame(t, const Locale('en'), 'en'));
}
