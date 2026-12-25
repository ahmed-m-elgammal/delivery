import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/vendor_deal_rail.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

Vendor _vendor(
  String id, {
  String? offerEn,
  String? offerAr,
  VendorStatus status = VendorStatus.open,
}) => Vendor(
  id: id,
  nameEn: 'Shop $id',
  nameAr: 'متجر $id',
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  etaMinMinutes: 20,
  etaMaxMinutes: 30,
  deliveryFeePiasters: 1500,
  status: status,
  hoursLineEn: '',
  hoursLineAr: '',
  categoriesEn: const ['Falafel'],
  categoriesAr: const ['فلافل'],
  fleet: DeliveryFleet.marketak,
  offerEn: offerEn,
  offerAr: offerAr,
  offerEndsAt: offerEn == null ? null : DateTime.utc(2026, 12, 30),
);

Future<void> _pumpRail(
  WidgetTester tester, {
  required List<Vendor> vendors,
  required Locale locale,
  double width = 360,
}) async {
  tester.view.physicalSize = Size(width * 3, 800 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      theme: brandTestTheme(),
      localizationsDelegates: CatalogLocalizations.localizationsDelegates,
      supportedLocales: CatalogLocalizations.supportedLocales,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: VendorDealRail(vendors: vendors),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('nothing on offer draws nothing at all', (tester) async {
    await _pumpRail(tester, vendors: const [], locale: const Locale('en'));
    // no heading, no box, not even the gap the rail takes when it draws
    expect(find.byType(VendorDealCard), findsNothing);
    expect(tester.getSize(find.byType(VendorDealRail)), Size.zero);
  });

  testWidgets('one card per shop on offer, with the claim it may make', (
    tester,
  ) async {
    await _pumpRail(
      tester,
      vendors: [
        _vendor('a', offerEn: '20% off the menu', offerAr: 'خصم 20% على المنيو'),
        _vendor('b', offerEn: 'Free side', offerAr: 'طبق مجاني'),
      ],
      locale: const Locale('en'),
    );
    expect(find.byType(VendorDealCard), findsNWidgets(2));
    expect(find.text('20% off the menu'), findsOneWidget);
    expect(find.text('Shop a'), findsOneWidget);
    // the real fee and time every card on home shows, not a made-up one
    expect(find.textContaining('15 EGP'), findsWidgets);
  });

  testWidgets('Arabic draws the Arabic claim and mirrors the rail', (
    tester,
  ) async {
    await _pumpRail(
      tester,
      vendors: [
        _vendor('a', offerEn: '20% off the menu', offerAr: 'خصم 20% على المنيو'),
        _vendor('b', offerEn: 'Free side', offerAr: 'طبق مجاني'),
      ],
      locale: const Locale('ar'),
    );
    expect(find.text('خصم 20% على المنيو'), findsOneWidget);
    expect(find.text('20% off the menu'), findsNothing);
    // right to left: the first card sits at the right edge, so its left edge
    // is further right than the second card's
    final first = tester.getTopLeft(find.byType(VendorDealCard).at(0)).dx;
    final second = tester.getTopLeft(find.byType(VendorDealCard).at(1)).dx;
    expect(first, greaterThan(second));
  });

  testWidgets('English keeps the first card on the left', (tester) async {
    await _pumpRail(
      tester,
      vendors: [
        _vendor('a', offerEn: '20% off the menu', offerAr: 'خصم 20%'),
        _vendor('b', offerEn: 'Free side', offerAr: 'طبق مجاني'),
      ],
      locale: const Locale('en'),
    );
    final first = tester.getTopLeft(find.byType(VendorDealCard).at(0)).dx;
    final second = tester.getTopLeft(find.byType(VendorDealCard).at(1)).dx;
    expect(first, lessThan(second));
  });

  // The rail draws in both languages, so it gets a golden in each, like every
  // other widget that does (AGENTS.md rule 3). Both cards have no cover photo
  // in this frame, which is also the state most shops are in until they upload
  // one: the golden pins the layout, not a picture.
  for (final locale in [const Locale('en'), const Locale('ar')]) {
    testWidgets('golden: the rail at 360 (${locale.languageCode})', (
      tester,
    ) async {
      await _pumpRail(
        tester,
        vendors: [
          _vendor(
            'a',
            offerEn: '20% off the whole menu',
            offerAr: 'خصم 20% على المنيو كله',
          ),
          _vendor('b', offerEn: 'Free tahini salad', offerAr: 'سلطة طحينة مجانية'),
        ],
        locale: locale,
      );
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile(
          'goldens/vendor_deal_rail_${locale.languageCode}.png',
        ),
      );
    });
  }

  testWidgets('a closed shop says when it opens', (tester) async {
    await _pumpRail(
      tester,
      vendors: [
        _vendor(
          'a',
          offerEn: '20% off the menu',
          offerAr: 'خصم 20%',
          status: VendorStatus.closed,
        ),
      ],
      locale: const Locale('en'),
    );
    expect(find.textContaining('Opens'), findsOneWidget);
  });
}
