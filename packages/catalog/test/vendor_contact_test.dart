import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';

/// The vendor page's contact row and its section chips, from the two gaps in
/// the vendor-page gap list: a branch whose numbers the app cannot dial, and a
/// section whose products are all hidden.
class _Repository extends FakeCatalogRepository {
  const _Repository({this.phones = const ['0100 123 4567'], this.hideSection});

  final List<String> phones;

  /// A section whose products never reach the page, the way a weight-only or
  /// variant-less menu arrives today.
  final String? hideSection;

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async {
    final base = await super.fetchVendor(vendorId);
    return VendorPageData(
      vendor: base.vendor,
      addressEn: base.addressEn,
      addressAr: base.addressAr,
      phones: phones,
      sections: base.sections,
      products: hideSection == null
          ? base.products
          : [
              for (final product in base.products)
                if (product.sectionId != hideSection) product,
            ],
    );
  }
}

Widget _host(
  _Repository repository, {
  ValueChanged<String>? onCall,
  ValueChanged<String>? onWhatsApp,
}) => MaterialApp(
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
    onCall: onCall,
    onWhatsApp: onWhatsApp,
  ),
);

Future<void> _load(
  WidgetTester tester,
  _Repository repository, {
  ValueChanged<String>? onCall,
  ValueChanged<String>? onWhatsApp,
}) async {
  await tester.pumpWidget(_host(repository, onCall: onCall, onWhatsApp: onWhatsApp));
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('contact is the compact row, not full-width buttons', (
    tester,
  ) async {
    await _load(tester, const _Repository(), onCall: (_) {}, onWhatsApp: (_) {});
    final row = tester.widget<AppContactActions>(find.byType(AppContactActions));
    expect(row.compact, isTrue);
  });

  testWidgets('every number the branch has is on the page', (tester) async {
    await _load(
      tester,
      const _Repository(phones: ['0100 123 4567', '068 333 4444']),
    );
    expect(find.text('0100 123 4567 · 068 333 4444'), findsOneWidget);
  });

  testWidgets('a branch with no number gets one line, not two dead buttons', (
    tester,
  ) async {
    await _load(tester, const _Repository(phones: []));
    expect(find.text('This vendor has no contact number'), findsOneWidget);
    expect(find.text('Call'), findsNothing);
    expect(find.text('WhatsApp'), findsNothing);
  });

  testWidgets('a number this app cannot dial gets the same line', (
    tester,
  ) async {
    await _load(tester, const _Repository(phones: ['+971 50 123 4567']));
    expect(find.text('This vendor has no contact number'), findsOneWidget);
    expect(find.text('Call'), findsNothing);
    expect(find.text('WhatsApp'), findsNothing);
    // the number the vendor typed still reads on the page
    expect(find.text('+971 50 123 4567'), findsOneWidget);
  });

  testWidgets('the button names, and dials, the number beside it', (
    tester,
  ) async {
    // the first number cannot be dialled, so the page must not offer a plain
    // Call button that dials the second one silently
    final dialled = <String>[];
    await _load(
      tester,
      const _Repository(phones: ['+971 50 123 4567', '0100 123 4567']),
      onCall: dialled.add,
      onWhatsApp: dialled.add,
    );
    expect(find.text('Call 0100 123 4567'), findsOneWidget);
    expect(find.text('WhatsApp 0100 123 4567'), findsOneWidget);
    expect(find.text('Call'), findsNothing);
    await tester.tap(find.text('Call 0100 123 4567'));
    expect(dialled, ['0100 123 4567']);
  });

  test('a section whose products are all hidden is not offered', () async {
    final vm = VendorViewModel(
      vendorId: 'abu-tarek',
      repository: const _Repository(hideSection: 'drinks'),
      cartRepository: InMemoryCartRepository.fixture(),
    );
    await vm.load();
    expect(vm.sections.map((section) => section.id), isNot(contains('drinks')));
    expect(vm.sections, hasLength(3));
  });
}
