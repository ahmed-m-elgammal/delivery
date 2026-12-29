import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:catalog/src/data/catalog_mapper.dart';
import 'package:catalog/src/presentation/widgets/menu_section_chips.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// Idea 8 (26 Dec 2026): every menu chip says how much is behind it, counted
/// from the menu the page has already loaded - nothing is asked of the server,
/// and selecting one chip never changes another chip's number.

const _sections = [
  MenuSection(id: 'grills', nameEn: 'Grills', nameAr: 'مشاوي'),
  MenuSection(id: 'drinks', nameEn: 'Drinks', nameAr: 'مشروبات'),
];

Widget _host({
  Map<String, int> counts = const {},
  int? allCount,
  Locale locale = const Locale('en'),
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  locale: locale,
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: Directionality(
    textDirection: direction,
    child: Scaffold(
      body: MenuSectionChips(
        sections: _sections,
        selectedId: null,
        onSelect: (_) {},
        counts: counts,
        allCount: allCount,
      ),
    ),
  ),
);

VendorViewModel _fixtureVm() => VendorViewModel(
  vendorId: 'abu-tarek',
  repository: const FakeCatalogRepository(),
  cartRepository: InMemoryCartRepository.fixture(),
);

/// A catalogue whose menu holds an item with no category: 0032 leaves
/// `items.category_id` null when an approved edit names no section, and such a
/// row belongs to no chip and is drawn nowhere.
class _OrphanCatalog extends CatalogRepository {
  const _OrphanCatalog();

  @override
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) =>
      throw UnimplementedError();

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async => VendorPageData(
    vendor: const Vendor(
      id: 'abu-tarek',
      nameEn: 'Abu Tarek',
      nameAr: 'أبو طارق',
      typeEn: 'Restaurant',
      typeAr: 'مطعم',
      etaMinMinutes: 25,
      etaMaxMinutes: 35,
      deliveryFeePiasters: 1500,
      status: VendorStatus.open,
      hoursLineEn: 'Open',
      hoursLineAr: 'مفتوح',
      categoriesEn: ['Grills'],
      categoriesAr: ['مشاوي'],
      fleet: DeliveryFleet.marketak,
    ),
    addressEn: 'El Salam St',
    addressAr: 'شارع السلام',
    sections: _sections,
    products: const [
      Product(
        id: 'kofta',
        nameEn: 'Kofta',
        nameAr: 'كفتة',
        sectionId: 'grills',
        pricePiasters: 12000,
        descriptionEn: '',
        descriptionAr: '',
      ),
      Product(
        id: 'pepsi',
        nameEn: 'Pepsi',
        nameAr: 'بيبسي',
        sectionId: 'drinks',
        pricePiasters: 1500,
        descriptionEn: '',
        descriptionAr: '',
      ),
      // no category at all
      Product(
        id: 'orphan',
        nameEn: 'Unfiled dish',
        nameAr: 'طبق بلا قسم',
        sectionId: '',
        pricePiasters: 5000,
        descriptionEn: '',
        descriptionAr: '',
      ),
    ],
  );
}

void main() {
  test('the counts are the fixture menu, section by section', () async {
    final vm = _fixtureVm();
    await vm.load();
    expect(vm.productCount, 7);
    expect(vm.sectionCounts, {
      'popular': 2,
      'grills': 3,
      'drinks': 1,
      'sides': 1,
    });
  });

  test('choosing a section does not change the numbers', () async {
    final vm = _fixtureVm();
    await vm.load();
    final before = Map<String, int>.of(vm.sectionCounts);
    vm.selectSection('grills');
    expect(vm.sectionCounts, before);
    expect(vm.productCount, 7);
    // the filter itself still works
    expect(vm.products, hasLength(3));
  });

  test('an item in no section is drawn nowhere and counted nowhere', () async {
    final vm = VendorViewModel(
      vendorId: 'abu-tarek',
      repository: const _OrphanCatalog(),
      cartRepository: InMemoryCartRepository.fixture(),
    );
    await vm.load();
    expect(vm.data!.products, hasLength(3));
    // three products, but only two rows are drawn: the orphan is in no section,
    // so All says 2 and the list shows 2
    expect(vm.productCount, 2);
    expect(vm.sectionCounts, {'grills': 1, 'drinks': 1, '': 1});
    expect(vm.groups.fold(0, (sum, g) => sum + g.products.length), 2);
  });

  test('a dish in three sizes is three rows, a weighed one is one row', () {
    // the same rule as the chips: count what you can tap. The mapper makes one
    // product per variant, which is what the list draws - except a weighed
    // item, which is one row whatever its variants are, because the customer
    // buys an amount and not a size (0369).
    final rows = CatalogMapper.products([
      {
        'id': 'shawarma',
        'name': {'en': 'Shawarma', 'ar': 'شاورما'},
        'description': {'en': '', 'ar': ''},
        'category_id': 'grills',
        'is_available': true,
        'sold_by_weight': false,
        'item_variants': [
          {'id': 'v1', 'label': {'en': 'Small', 'ar': 'صغير'}, 'price': 5000},
          {'id': 'v2', 'label': {'en': 'Medium', 'ar': 'وسط'}, 'price': 7000},
          {'id': 'v3', 'label': {'en': 'Large', 'ar': 'كبير'}, 'price': 9000},
        ],
      },
      {
        'id': 'olives',
        'name': {'en': 'Olives', 'ar': 'زيتون'},
        'description': {'en': '', 'ar': ''},
        'category_id': 'grills',
        'is_available': true,
        'sold_by_weight': true,
        'item_variants': [
          {'id': 'v4', 'label': {'en': 'Kilo', 'ar': 'كيلو'}, 'price': 8000},
        ],
      },
    ]);
    expect(rows, hasLength(4));
    expect(rows.where((p) => p.nameEn.startsWith('Shawarma')), hasLength(3));
    expect(rows.where((p) => p.nameEn == 'Olives'), hasLength(1));
    expect(rows.last.soldByWeight, isTrue);
  });

  test('every chip the page draws has a count behind it', () async {
    final vm = _fixtureVm();
    await vm.load();
    // a section with nothing in it is not a chip at all, so no chip can read 0
    for (final section in vm.sections) {
      expect(vm.sectionCounts[section.id], greaterThan(0));
    }
    expect(vm.sections, hasLength(4));
  });

  testWidgets('English: each chip carries its count, All carries the total', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(counts: const {'grills': 3, 'drinks': 1}, allCount: 4),
    );
    await tester.pumpAndSettle();
    expect(find.text('Grills'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
  });

  testWidgets('Arabic, right to left: the same numbers, Western digits', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        counts: const {'grills': 3, 'drinks': 1},
        allCount: 4,
        locale: const Locale('ar'),
        direction: TextDirection.rtl,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('مشاوي'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('الكل'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
  });

  testWidgets('a chip with a count is one thing to a screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(counts: const {'grills': 3}, allCount: 4),
    );
    await tester.pumpAndSettle();
    // the word and its number are one node, not two
    expect(find.bySemanticsLabel(RegExp(r'Grills\s*3')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('no counts given: the chips are bare words, as before', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();
    expect(find.text('Grills'), findsOneWidget);
    expect(find.text('Drinks'), findsOneWidget);
    // only the two labels, no number anywhere in the row
    expect(find.byType(AppChip), findsNWidgets(3));
    expect(find.text('0'), findsNothing);
  });
}
