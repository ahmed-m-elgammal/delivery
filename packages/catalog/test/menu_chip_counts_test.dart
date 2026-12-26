import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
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
