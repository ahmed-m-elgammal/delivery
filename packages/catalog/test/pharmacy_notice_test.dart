import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:catalog/src/data/catalog_mapper.dart';
import 'package:catalog/src/presentation/widgets/pharmacy_notice.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';

/// The line a pharmacy's page carries above its menu (0341): the customer reads
/// what the shop sells, and that it sells no medicine, in their own language.
/// An ordinary shop's page says nothing about it.
///
/// The vendor here is built by `CatalogMapper` from the row `catalog_vendor_cards`
/// returns, not by hand: the notice hangs off `type_code`, so a fixture that
/// typed the field in itself would stay green the day the read stopped sending
/// it. That is the last test in this file.
class _Repository extends FakeCatalogRepository {
  const _Repository({required this.typeCode});

  /// What `catalog_vendor_cards` sent for `type_code`; null is the field
  /// missing from the answer.
  final String? typeCode;

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async {
    final base = await super.fetchVendor(vendorId);
    return VendorPageData(
      vendor: CatalogMapper.vendor(
        {
          'vendor_id': 'nour-pharmacy',
          'name': {'ar': 'صيدلية النور', 'en': 'El Nour Pharmacy'},
          if (typeCode != null) 'type_code': typeCode,
          'is_open': true,
          'prep_time_min': 15,
          'from_fee': 1000,
          'delivery_mode': 'platform_riders',
          'category_names': [
            {'ar': 'عناية', 'en': 'Care'},
          ],
        },
        typeName: {'ar': 'صيدلية', 'en': 'Pharmacy'},
      ),
      addressEn: base.addressEn,
      addressAr: base.addressAr,
      phones: base.phones,
      sections: base.sections,
      products: base.products,
      hours: base.hours,
    );
  }
}

Widget _host(_Repository repository, Locale locale) => MaterialApp(
  locale: locale,
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...OrdersLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: VendorScreen(
    vendorId: 'abu-tarek',
    repository: repository,
    cartRepository: InMemoryCartRepository.fixture(),
  ),
);

Future<void> _load(
  WidgetTester tester,
  _Repository repository, {
  Locale locale = const Locale('en'),
}) async {
  // start from an empty tree, so a second load in one test builds a new page
  // instead of reusing the first one's state and its already-loaded vendor
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(_host(repository, locale));
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

void main() {
  for (final locale in const [Locale('en'), Locale('ar')]) {
    testWidgets('a pharmacy page says what it sells (${locale.languageCode})', (
      tester,
    ) async {
      await _load(
        tester,
        const _Repository(typeCode: 'pharmacy'),
        locale: locale,
      );
      expect(find.byType(PharmacyNotice), findsOneWidget);
      // the words are the app's, in the reader's language, not the row's own
      final l10n = CatalogLocalizations.of(
        tester.element(find.byType(PharmacyNotice)),
      );
      expect(find.text(l10n.pharmacyNoticeTitle), findsOneWidget);
      expect(find.text(l10n.pharmacyNoticeBody), findsOneWidget);
    });
  }

  testWidgets('the notice says more than the card subtitle', (tester) async {
    await _load(
      tester,
      const _Repository(typeCode: 'pharmacy'),
      locale: const Locale('ar'),
    );
    final ar = CatalogLocalizations.of(
      tester.element(find.byType(PharmacyNotice)),
    );
    // the heading and the card's subtitle are the same words, so the sentence
    // under it is what proves the notice is on the page: it carries a word
    // ("الأدوية") the subtitle does not
    expect(ar.pharmacyNoticeBody, contains('الأدوية'));
    expect(ar.kindPharmacySubtitle, isNot(contains('الأدوية')));
    expect(find.text(ar.pharmacyNoticeBody), findsOneWidget);
  });

  testWidgets('the row is what makes a page a pharmacy', (tester) async {
    await _load(tester, const _Repository(typeCode: 'pharmacy'));
    expect(find.byType(PharmacyNotice), findsOneWidget);

    // the same row with no type_code, which is what a read that stopped
    // sending the field would answer: the page has nothing to go on, and this
    // is the assertion that fails the day the notice and the field part ways
    await _load(tester, const _Repository(typeCode: null));
    expect(find.byType(PharmacyNotice), findsNothing);
  });

  testWidgets('an ordinary shop page carries no notice', (tester) async {
    await _load(tester, const _Repository(typeCode: 'restaurant'));
    expect(find.byType(PharmacyNotice), findsNothing);
  });

  testWidgets('a market page carries no notice either', (tester) async {
    await _load(tester, const _Repository(typeCode: 'market'));
    expect(find.byType(PharmacyNotice), findsNothing);
  });
}
