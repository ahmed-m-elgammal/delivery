import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';

/// What the vendor page says where the address belongs, in both languages:
/// the branch's own address with none of our note in it, one honest line in
/// customer words when the branch has not set one, and a third line when the
/// read that carries the address failed.
///
/// The page shows the address only. The customer app carries no phone line and
/// no Call or WhatsApp button since Ali's 27 Dec decision; the number stays
/// with the vendor and the admin.
class _AddressRepository extends FakeCatalogRepository {
  const _AddressRepository({
    this.addressEn = '',
    this.addressAr = '',
    this.branchUnavailable = false,
  });

  final String addressEn;
  final String addressAr;

  /// True when the branch read failed: the page then has no address to show,
  /// and says that instead of saying the vendor has none.
  final bool branchUnavailable;

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async {
    final base = await super.fetchVendor(vendorId);
    return VendorPageData(
      vendor: base.vendor,
      addressEn: addressEn,
      addressAr: addressAr,
      branchUnavailable: branchUnavailable,
      branchError: branchUnavailable ? StateError('the branch read failed') : null,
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
  bool branchUnavailable = false,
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
          branchUnavailable: branchUnavailable,
        ),
        cartRepository: InMemoryCartRepository.fixture(),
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
  });

  testWidgets('a branch with no address says so in Arabic', (tester) async {
    await _open(tester, const Locale('ar'), '');
    expect(find.text('العنوان غير متاح'), findsOneWidget);
  });

  testWidgets('a failed branch read says the address could not be loaded', (
    tester,
  ) async {
    await _open(tester, const Locale('en'), '', branchUnavailable: true);
    expect(find.text('Address could not be loaded'), findsOneWidget);
    // not the same sentence as a vendor who has set no address: the page
    // knows its read failed, and saying otherwise is what Ali's phone showed
    expect(find.text('Address not available'), findsNothing);
  });

  testWidgets('a failed branch read says so in Arabic too', (tester) async {
    await _open(tester, const Locale('ar'), '', branchUnavailable: true);
    expect(find.text('تعذر تحميل العنوان'), findsOneWidget);
    expect(find.text('العنوان غير متاح'), findsNothing);
  });

  testWidgets('the page shows the address and never the shop number', (
    tester,
  ) async {
    // the fixture branch has numbers stored; the customer page must not print
    // one, and must offer no Call or WhatsApp to reach it
    await _open(tester, const Locale('en'), 'El Salam St, Al Arish');
    expect(find.text('El Salam St, Al Arish'), findsOneWidget);
    expect(find.text('0100 123 4567'), findsNothing);
    expect(find.text('Call'), findsNothing);
    expect(find.text('WhatsApp'), findsNothing);
    expect(find.text('This vendor has no contact number'), findsNothing);
  });
}
