import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';

/// What the vendor page says where the address belongs, in both languages:
/// the branch's own address with no note of ours in it, or one honest line in
/// customer words when the branch has not set one.
class _AddressRepository extends FakeCatalogRepository {
  const _AddressRepository({
    this.addressEn = '',
    this.addressAr = '',
    this.phones,
  });

  final String addressEn;
  final String addressAr;

  /// Null keeps the fixture's number; an empty list is a branch whose seeded
  /// phone was taken out, which is what production's seed now writes.
  final List<String>? phones;

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async {
    final base = await super.fetchVendor(vendorId);
    return VendorPageData(
      vendor: base.vendor,
      addressEn: addressEn,
      addressAr: addressAr,
      phones: phones ?? base.phones,
      sections: base.sections,
      products: base.products,
      hours: base.hours,
    );
  }
}

Future<void> _open(
  WidgetTester tester,
  Locale locale,
  String addressEn, {
  List<String>? phones,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        ...CatalogLocalizations.localizationsDelegates,
        ...OrdersLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CatalogLocalizations.supportedLocales,
      home: VendorScreen(
        vendorId: 'abu-tarek',
        repository: _AddressRepository(
          addressEn: addressEn,
          addressAr: addressEn,
          phones: phones,
        ),
        cartRepository: InMemoryCartRepository.fixture(),
        onCall: (_) {},
        onWhatsApp: (_) {},
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a seeded address shows the address and none of our note', (
    tester,
  ) async {
    await _open(
      tester,
      const Locale('en'),
      'Heliopolis, Cairo (seed location, not a verified storefront)',
    );
    expect(find.text('Heliopolis, Cairo'), findsOneWidget);
    expect(find.textContaining('seed location'), findsNothing);
    expect(find.textContaining('storefront'), findsNothing);
  });

  testWidgets('a branch with no address says so in English', (tester) async {
    await _open(tester, const Locale('en'), '');
    expect(find.text('Address not available'), findsOneWidget);
    expect(find.text(''), findsNothing);
  });

  testWidgets('a branch with no address says so in Arabic', (tester) async {
    await _open(tester, const Locale('ar'), '');
    expect(find.text('العنوان غير متاح'), findsOneWidget);
  });

  testWidgets('a branch the seed left without a phone has no dial target', (
    tester,
  ) async {
    // the seed no longer stores a number for the four demo branches: a page
    // that says there is no contact is right, a page that dials a stranger is
    // not, so nothing here may be tappable
    await _open(tester, const Locale('en'), 'El Salam St, Al Arish', phones: []);
    expect(find.text('Call'), findsNothing);
    expect(find.text('WhatsApp'), findsNothing);
    expect(find.text('This vendor has no contact number'), findsOneWidget);
  });
}
