import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/menu_item_row.dart';
import 'package:catalog/src/presentation/widgets/menu_section_chips.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

/// English and Arabic previews of the two widgets this slice changed, so the
/// pill and the in-row stepper can be reviewed as pictures, not only tests.
const _sections = [
  MenuSection(id: 'popular', nameEn: 'Most ordered', nameAr: 'الأكثر طلباً'),
  MenuSection(id: 'grills', nameEn: 'Grills', nameAr: 'مشاوي'),
  MenuSection(id: 'drinks', nameEn: 'Drinks', nameAr: 'مشروبات'),
];

const _product = Product(
  id: 'shawarma',
  nameEn: 'Shawarma wrap',
  nameAr: 'شاورما فراخ',
  sectionId: 'grills',
  pricePiasters: 7000,
  descriptionEn: 'Bread, chicken and garlic sauce',
  descriptionAr: 'خبز ودجاج وصوص ثوم',
);

Widget _scene(
  List<Widget> children, {
  required TextDirection direction,
  required Locale locale,
}) =>
    MaterialApp(
      theme: brandTestTheme(),
      locale: locale,
      localizationsDelegates: const [
        ...CatalogLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CatalogLocalizations.supportedLocales,
      home: Directionality(
        textDirection: direction,
        child: Scaffold(
          body: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ),
      ),
    );

void main() {
  setUpAll(loadBrandFonts);

  Future<void> shot(
    WidgetTester tester,
    String name,
    List<Widget> children,
    TextDirection direction,
    Locale locale,
  ) async {
    await tester.pumpWidget(
      _scene(children, direction: direction, locale: locale),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('menu chips with the sliding pill, English', (tester) async {
    await shot(tester, 'menu_chips_en', [
      MenuSectionChips(
        sections: _sections,
        selectedId: 'grills',
        onSelect: (_) {},
      ),
      const SizedBox(height: 24),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: MenuItemRow(
          product: _product,
          onAdd: _noop,
          quantity: 2,
          onQuantityChanged: _noopInt,
        ),
      ),
    ], TextDirection.ltr, const Locale('en'));
  });

  testWidgets('menu chips with the sliding pill, Arabic', (tester) async {
    await shot(tester, 'menu_chips_ar', [
      MenuSectionChips(
        sections: _sections,
        selectedId: 'grills',
        onSelect: (_) {},
      ),
      const SizedBox(height: 24),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: MenuItemRow(
          product: _product,
          onAdd: _noop,
          quantity: 2,
          onQuantityChanged: _noopInt,
        ),
      ),
    ], TextDirection.rtl, const Locale('ar'));
  });
}

void _noop() {}

void _noopInt(int value) {}
