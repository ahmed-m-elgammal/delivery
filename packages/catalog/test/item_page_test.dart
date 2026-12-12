import 'dart:async';

import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'support/item_fixtures.dart';

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('the item opens on the server price, with a required group still '
      'to answer', (tester) async {
    final pricing = FakeItemPricing();
    await tester.pumpWidget(
      hostItem(cart: InMemoryCartRepository(), pricing: pricing),
    );
    await settleItem(tester);
    // the required group has no answer: the item says "from" the menu's price
    expect(find.textContaining('from'), findsOneWidget);
    expect(find.text('Choose one'), findsOneWidget);
  });

  testWidgets('answering the required group shows the server total and '
      'enables add', (tester) async {
    final pricing = FakeItemPricing();
    await tester.pumpWidget(
      hostItem(cart: InMemoryCartRepository(), pricing: pricing),
    );
    await settleItem(tester);
    await tester.tap(find.text('Medium'));
    await settleItem(tester);
    // 10000 + 100 for the one choice, formatted for English
    expect(find.textContaining('101'), findsWidgets);
    final button = tester.widget<AppButton>(find.byType(AppButton));
    expect(button.onPressed, isNotNull);
  });

  testWidgets('a single-answer group swaps its answer instead of adding one', (
    tester,
  ) async {
    final cart = InMemoryCartRepository();
    await tester.pumpWidget(hostItem(cart: cart, pricing: FakeItemPricing()));
    await settleItem(tester);
    await tester.tap(find.text('Medium'));
    await settleItem(tester);
    await tester.tap(find.text('Well done'));
    await settleItem(tester);
    expect(find.byIcon(Icons.radio_button_checked_rounded), findsOneWidget);
  });

  testWidgets('a multiple-answer group stops at its limit', (tester) async {
    await tester.pumpWidget(
      hostItem(cart: InMemoryCartRepository(), pricing: FakeItemPricing()),
    );
    await settleItem(tester);
    await tester.tap(find.text('Medium'));
    await settleItem(tester);
    await tester.tap(find.text('Cheese'));
    await settleItem(tester);
    await tester.tap(find.text('Garlic'));
    await settleItem(tester);
    await tester.tap(find.text('Spicy'));
    await settleItem(tester);
    // the third extra is refused: two is the group's max
    expect(find.byIcon(Icons.check_box_rounded), findsNWidgets(2));
  });

  testWidgets('a switched-off choice cannot be picked', (tester) async {
    await tester.pumpWidget(
      hostItem(cart: InMemoryCartRepository(), pricing: FakeItemPricing()),
    );
    await settleItem(tester);
    await tester.tap(find.text('Sold out extra'));
    await settleItem(tester);
    expect(find.byIcon(Icons.check_box_rounded), findsNothing);
    expect(find.text('Sold out'), findsOneWidget);
  });

  testWidgets('add to cart writes the choices and the server unit price', (
    tester,
  ) async {
    final cart = InMemoryCartRepository();
    await tester.pumpWidget(hostItem(cart: cart, pricing: FakeItemPricing()));
    await settleItem(tester);
    await tester.tap(find.text('Medium'));
    await settleItem(tester);
    await tester.tap(find.text('Cheese'));
    await settleItem(tester);
    await tester.tap(find.byType(AppButton));
    await settleItem(tester);
    final line = cart.parts.value.single.lines.single;
    expect(line.options.map((o) => o.id).toList(), ['cheese', 'medium']);
    expect(line.unitPricePiasters, 10200);
    expect(line.quantity, 1);
  });

  testWidgets('two selections of one item are two cart lines', (tester) async {
    final cart = InMemoryCartRepository();
    await tester.pumpWidget(hostItem(cart: cart, pricing: FakeItemPricing()));
    await settleItem(tester);
    await tester.tap(find.text('Medium'));
    await settleItem(tester);
    await tester.tap(find.byType(AppButton));
    await settleItem(tester);
    await tester.tap(find.text('Well done'));
    await settleItem(tester);
    await tester.tap(find.byType(AppButton));
    await settleItem(tester);
    final lines = cart.parts.value.single.lines;
    expect(lines.length, 2);
    expect(lines.first.key, isNot(lines.last.key));
  });

  testWidgets('the quantity is priced by the server too', (tester) async {
    await tester.pumpWidget(
      hostItem(cart: InMemoryCartRepository(), pricing: FakeItemPricing()),
    );
    await settleItem(tester);
    await tester.tap(find.text('Medium'));
    await settleItem(tester);
    await tester.tap(find.byIcon(Icons.add_rounded).last);
    await settleItem(tester);
    // 10100 x 2 = 20200, and the app never did that sum itself
    expect(find.textContaining('202'), findsWidgets);
  });

  testWidgets('a refusal that is not an unanswered group is shown with a retry', (
    tester,
  ) async {
    await tester.pumpWidget(
      hostItem(
        cart: InMemoryCartRepository(),
        pricing: FakeItemPricing(refuse: 'option_unavailable'),
      ),
    );
    await settleItem(tester);
    expect(find.textContaining('could not price'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('the quantity on screen is the quantity the cart gets', (
    tester,
  ) async {
    final cart = InMemoryCartRepository();
    await tester.pumpWidget(hostItem(cart: cart, pricing: FakeItemPricing()));
    await settleItem(tester);
    await tester.tap(find.text('Medium'));
    await settleItem(tester);
    // two more, so the line is three
    await tester.tap(find.byIcon(Icons.add_rounded).last);
    await settleItem(tester);
    await tester.tap(find.byIcon(Icons.add_rounded).last);
    await settleItem(tester);
    await tester.tap(find.byType(AppButton));
    await settleItem(tester);
    final line = cart.parts.value.single.lines.single;
    expect(line.quantity, 3);
    expect(line.unitPricePiasters, 10100);
  });

  testWidgets('Add is closed while a new price is being read, so a tap cannot '
      'write the previous selection', (tester) async {
    final pricing = FakeItemPricing();
    final cart = InMemoryCartRepository();
    await tester.pumpWidget(hostItem(cart: cart, pricing: pricing));
    await settleItem(tester);
    await tester.tap(find.text('Medium'));
    await settleItem(tester);
    expect(
      tester.widget<AppButton>(find.byType(AppButton)).onPressed,
      isNotNull,
    );

    // the server has not answered the new selection yet
    final hold = Completer<void>();
    pricing.hold = hold;
    await tester.tap(find.text('Well done'));
    await tester.pump();
    expect(tester.widget<AppButton>(find.byType(AppButton)).onPressed, isNull);
    await tester.tap(find.byType(AppButton));
    await tester.pump();
    expect(cart.parts.value, isEmpty);

    hold.complete();
    await settleItem(tester);
    expect(
      tester.widget<AppButton>(find.byType(AppButton)).onPressed,
      isNotNull,
    );
  });

  testWidgets('tapping the summary folds the item back into its row', (
    tester,
  ) async {
    var collapsed = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CatalogLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ItemExpandedBlock(
              vendor: testVendor,
              product: testProduct,
              cartRepository: InMemoryCartRepository(),
              pricing: FakeItemPricing(),
              onCollapse: () => collapsed = true,
            ),
          ),
        ),
      ),
    );
    await settleItem(tester);
    await tester.tap(find.text('Shawarma - Large'));
    expect(collapsed, isTrue);
  });

  testWidgets('Arabic renders the choices and the hints in Arabic', (
    tester,
  ) async {
    await tester.pumpWidget(
      hostItem(
        cart: InMemoryCartRepository(),
        pricing: FakeItemPricing(),
        locale: const Locale('ar'),
      ),
    );
    await settleItem(tester);
    expect(find.text('إضافات'), findsOneWidget);
    expect(find.text('اختار واحد'), findsOneWidget);
    expect(find.text('أضف للسلة'), findsOneWidget);
  });
}
