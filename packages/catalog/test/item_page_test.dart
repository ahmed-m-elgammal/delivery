import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// A stand-in for price_item_line: the base price plus 100 per choice, times
/// the quantity. It answers what the screen asks for without pretending to be
/// the server's pricing rules, which the SQL suite tests.
class _FakePricing implements ItemPricing {
  _FakePricing({this.refuse});

  /// When set, every call throws this code (group_min, option_unavailable...).
  final String? refuse;
  int calls = 0;

  @override
  Future<ItemLinePrice> priceLine({
    required String variantId,
    List<String> optionIds = const [],
    int quantity = 1,
  }) async {
    calls++;
    final code = refuse;
    if (code != null) throw ItemPriceFailure('price_item_line:$code');
    // the real resolver refuses a required group with no answer, which is how
    // the page knows to show "from" and keep Add disabled
    for (final group in _product.optionGroups) {
      final chosen = optionIds.where(
        (id) => group.options.any((option) => option.id == id),
      );
      if (chosen.length < group.minSelect) {
        throw const ItemPriceFailure('price_item_line:group_min');
      }
    }
    final unit = 10000 + 100 * optionIds.length;
    return ItemLinePrice(
      unitPricePiasters: unit,
      basePricePiasters: 10000,
      optionsTotalPiasters: 100 * optionIds.length,
      quantity: quantity,
      lineTotalPiasters: unit * quantity,
      options: [
        for (final id in optionIds)
          ChosenOption(
            id: id,
            nameEn: 'Cheese',
            nameAr: 'جبنة',
            pricePiasters: 100,
          ),
      ],
    );
  }
}

const _extras = ItemOptionGroup(
  id: 'g-extras',
  nameEn: 'Extras',
  nameAr: 'إضافات',
  kind: ItemOptionKind.multiple,
  minSelect: 0,
  maxSelect: 2,
  options: [
    ItemOption(
      id: 'cheese',
      nameEn: 'Cheese',
      nameAr: 'جبنة',
      pricePiasters: 500,
    ),
    ItemOption(
      id: 'garlic',
      nameEn: 'Garlic',
      nameAr: 'تومية',
      pricePiasters: 300,
    ),
    ItemOption(id: 'spicy', nameEn: 'Spicy', nameAr: 'حار', pricePiasters: 200),
    ItemOption(
      id: 'off',
      nameEn: 'Sold out extra',
      nameAr: 'نفد',
      pricePiasters: 100,
      isAvailable: false,
    ),
  ],
);

const _cooking = ItemOptionGroup(
  id: 'g-cooking',
  nameEn: 'How it is cooked',
  nameAr: 'درجة التسوية',
  kind: ItemOptionKind.single,
  minSelect: 1,
  maxSelect: 1,
  options: [
    ItemOption(id: 'medium', nameEn: 'Medium', nameAr: 'وسط', pricePiasters: 0),
    ItemOption(
      id: 'well',
      nameEn: 'Well done',
      nameAr: 'مستوي',
      pricePiasters: 0,
    ),
  ],
);

const _vendor = Vendor(
  id: 'v1',
  nameEn: 'Abu Tarek',
  nameAr: 'أبو طارق',
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  etaMinMinutes: 20,
  etaMaxMinutes: 30,
  deliveryFeePiasters: 1500,
  status: VendorStatus.open,
  hoursLineEn: '',
  hoursLineAr: '',
  categoriesEn: [],
  categoriesAr: [],
  fleet: DeliveryFleet.marketak,
  recentOrders: 10,
);

const _product = Product(
  id: 'variant-large',
  nameEn: 'Shawarma - Large',
  nameAr: 'شاورما - كبير',
  sectionId: 'grills',
  pricePiasters: 10000,
  descriptionEn: 'Bread, chicken and garlic sauce',
  descriptionAr: 'خبز ودجاج وصوص ثوم',
  optionGroups: [_extras, _cooking],
);

Widget _host({
  required InMemoryCartRepository cart,
  required _FakePricing pricing,
  Locale locale = const Locale('en'),
}) => MaterialApp(
  locale: locale,
  theme: brandTestTheme(),
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: ItemScreen(
    vendor: _vendor,
    product: _product,
    cartRepository: cart,
    pricing: pricing,
  ),
);

/// Pumps the page and lets the price answer land. Not pumpAndSettle: the add
/// button shows a spinner while it has no figure yet, and an indeterminate
/// spinner never settles.
Future<void> _settle(WidgetTester tester) async {
  // a tall phone: the choices sit below the photo, and a sliver list only
  // builds what fits
  tester.view.physicalSize = const Size(1170, 4800);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 30));
}

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('the page opens on the server price, with a required group still '
      'to answer', (tester) async {
    final pricing = _FakePricing();
    await tester.pumpWidget(
      _host(cart: InMemoryCartRepository(), pricing: pricing),
    );
    await _settle(tester);
    // the required group has no answer: the page says "from" the menu's price
    expect(find.textContaining('from'), findsOneWidget);
    expect(find.text('Choose one'), findsOneWidget);
  });

  testWidgets('answering the required group shows the server total and '
      'enables add', (tester) async {
    final pricing = _FakePricing();
    await tester.pumpWidget(
      _host(cart: InMemoryCartRepository(), pricing: pricing),
    );
    await _settle(tester);
    await tester.tap(find.text('Medium'));
    await _settle(tester);
    // 10000 + 100 for the one choice, formatted for English
    expect(find.textContaining('101'), findsWidgets);
    final button = tester.widget<AppButton>(find.byType(AppButton));
    expect(button.onPressed, isNotNull);
  });

  testWidgets('a single-answer group swaps its answer instead of adding one', (
    tester,
  ) async {
    final cart = InMemoryCartRepository();
    await tester.pumpWidget(_host(cart: cart, pricing: _FakePricing()));
    await _settle(tester);
    await tester.tap(find.text('Medium'));
    await _settle(tester);
    await tester.tap(find.text('Well done'));
    await _settle(tester);
    expect(find.byIcon(Icons.radio_button_checked_rounded), findsOneWidget);
  });

  testWidgets('a multiple-answer group stops at its limit', (tester) async {
    await tester.pumpWidget(
      _host(cart: InMemoryCartRepository(), pricing: _FakePricing()),
    );
    await _settle(tester);
    await tester.tap(find.text('Medium'));
    await _settle(tester);
    await tester.tap(find.text('Cheese'));
    await _settle(tester);
    await tester.tap(find.text('Garlic'));
    await _settle(tester);
    await tester.tap(find.text('Spicy'));
    await _settle(tester);
    // the third extra is refused: two is the group's max
    expect(find.byIcon(Icons.check_box_rounded), findsNWidgets(2));
  });

  testWidgets('a switched-off choice cannot be picked', (tester) async {
    await tester.pumpWidget(
      _host(cart: InMemoryCartRepository(), pricing: _FakePricing()),
    );
    await _settle(tester);
    await tester.tap(find.text('Sold out extra'));
    await _settle(tester);
    expect(find.byIcon(Icons.check_box_rounded), findsNothing);
    expect(find.text('Sold out'), findsOneWidget);
  });

  testWidgets('add to cart writes the choices and the server unit price', (
    tester,
  ) async {
    final cart = InMemoryCartRepository();
    await tester.pumpWidget(_host(cart: cart, pricing: _FakePricing()));
    await _settle(tester);
    await tester.tap(find.text('Medium'));
    await _settle(tester);
    await tester.tap(find.text('Cheese'));
    await _settle(tester);
    await tester.tap(find.byType(AppButton));
    await _settle(tester);
    final line = cart.parts.value.single.lines.single;
    expect(line.options.map((o) => o.id).toList(), ['cheese', 'medium']);
    expect(line.unitPricePiasters, 10200);
    expect(line.quantity, 1);
  });

  testWidgets('two selections of one item are two cart lines', (tester) async {
    final cart = InMemoryCartRepository();
    await tester.pumpWidget(_host(cart: cart, pricing: _FakePricing()));
    await _settle(tester);
    await tester.tap(find.text('Medium'));
    await _settle(tester);
    await tester.tap(find.byType(AppButton));
    await _settle(tester);
    await tester.tap(find.text('Well done'));
    await _settle(tester);
    await tester.tap(find.byType(AppButton));
    await _settle(tester);
    final lines = cart.parts.value.single.lines;
    expect(lines.length, 2);
    expect(lines.first.key, isNot(lines.last.key));
  });

  testWidgets('the quantity is priced by the server too', (tester) async {
    await tester.pumpWidget(
      _host(cart: InMemoryCartRepository(), pricing: _FakePricing()),
    );
    await _settle(tester);
    await tester.tap(find.text('Medium'));
    await _settle(tester);
    await tester.tap(find.byIcon(Icons.add_rounded).last);
    await _settle(tester);
    // 10100 x 2 = 20200, and the app never did that sum itself
    expect(find.textContaining('202'), findsWidgets);
  });

  testWidgets('a refusal that is not an unanswered group is shown with a retry', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        cart: InMemoryCartRepository(),
        pricing: _FakePricing(refuse: 'option_unavailable'),
      ),
    );
    await _settle(tester);
    expect(find.textContaining('could not price'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('Arabic renders the choices and the hints in Arabic', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        cart: InMemoryCartRepository(),
        pricing: _FakePricing(),
        locale: const Locale('ar'),
      ),
    );
    await _settle(tester);
    expect(find.text('إضافات'), findsOneWidget);
    expect(find.text('اختار واحد'), findsOneWidget);
    expect(find.text('أضف للسلة'), findsOneWidget);
  });
}
