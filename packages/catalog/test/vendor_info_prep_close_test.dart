import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/vendor_info_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The vendor page's own place for this: the delivery-time tile already says
/// how long the kitchen needs, so the line that says the kitchen cannot finish
/// before the shutters sits right there, in the same quiet voice as the rest of
/// the card. Information, not a warning: nothing is red, nothing is dismissed,
/// and nothing stops the customer ordering.
Vendor _vendor({
  int prep = 25,
  DateTime? closesAt,
  VendorStatus status = VendorStatus.open,
}) => Vendor(
  id: 'abu-tarek',
  nameEn: 'Abu Tarek Restaurant',
  nameAr: 'مطعم أبو طارق',
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  etaMinMinutes: prep,
  etaMaxMinutes: prep,
  deliveryFeePiasters: 1500,
  status: status,
  hoursLineEn: 'Open 9:00 AM - 11:00 PM',
  hoursLineAr: 'مفتوح 9:00 ص - 11:00 م',
  categoriesEn: const ['Falafel'],
  categoriesAr: const ['فلافل'],
  fleet: DeliveryFleet.marketak,
  closesAt: closesAt,
);

VendorPageData _data({
  int prep = 25,
  DateTime? closesAt,
  VendorStatus status = VendorStatus.open,
}) => VendorPageData(
  vendor: _vendor(prep: prep, closesAt: closesAt, status: status),
  addressEn: '12 Nile St, Giza',
  addressAr: '١٢ شارع النيل، الجيزة',
  sections: const [],
  products: const [],
);

Future<void> _pump(
  WidgetTester tester,
  VendorPageData data, {
  Locale locale = const Locale('en'),
  DateTime? now,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      theme: brandTestTheme(),
      localizationsDelegates: const [
        ...CatalogLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CatalogLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(child: VendorInfoCard(data: data, now: now)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadBrandFonts);

  final closing = DateTime(2026, 12, 26, 23, 0);
  final at = DateTime(2026, 12, 26, 22, 40);

  testWidgets('prep past the closing time says both numbers, plainly', (
    tester,
  ) async {
    await _pump(tester, _data(closesAt: closing), now: at);

    expect(
      find.text('This shop needs 25 minutes and closes in 20 minutes'),
      findsOneWidget,
    );
  });

  testWidgets('a kitchen that finishes before the shutters says nothing', (
    tester,
  ) async {
    final en = await CatalogLocalizations.delegate.load(const Locale('en'));
    await _pump(tester, _data(prep: 15, closesAt: closing), now: at);

    expect(find.text(en.vendorPrepPastClose(15, 20)), findsNothing);
    expect(find.textContaining('minutes and closes'), findsNothing);
  });

  testWidgets('a closed shop draws no line: its own refusal is the answer', (
    tester,
  ) async {
    await _pump(
      tester,
      _data(closesAt: closing, status: VendorStatus.closed),
      now: at,
    );

    expect(find.textContaining('minutes and closes'), findsNothing);
  });

  testWidgets('Arabic says it in Arabic, with the same numbers', (
    tester,
  ) async {
    await _pump(
      tester,
      _data(closesAt: closing),
      locale: const Locale('ar'),
      now: at,
    );

    expect(
      find.text('المحل محتاج 25 دقيقة ويقفل بعد 20 دقيقة'),
      findsOneWidget,
    );
  });

  testWidgets('a read with no closing time draws no line and no blank', (
    tester,
  ) async {
    await _pump(tester, _data(), now: at);

    expect(find.textContaining('minutes and closes'), findsNothing);
  });

  testWidgets('a read with no prep time draws no line', (tester) async {
    await _pump(tester, _data(prep: 0, closesAt: closing), now: at);

    expect(find.textContaining('minutes and closes'), findsNothing);
  });
}
