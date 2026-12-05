import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/menu_item_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

const _product = Product(
  id: 'shawarma',
  nameEn: 'Shawarma',
  nameAr: 'شاورما',
  sectionId: 'grills',
  pricePiasters: 7000,
  descriptionEn: 'Bread, chicken and garlic sauce',
  descriptionAr: 'خبز ودجاج وصوص ثوم',
);

Widget _host({int quantity = 0, ValueChanged<int>? onQuantityChanged}) =>
    MaterialApp(
      localizationsDelegates: const [
        ...CatalogLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CatalogLocalizations.supportedLocales,
      home: Scaffold(
        body: MenuItemRow(
          product: _product,
          onAdd: () {},
          quantity: quantity,
          onQuantityChanged: onQuantityChanged,
        ),
      ),
    );

void main() {
  testWidgets('an empty row keeps the add button and no stepper', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    expect(find.byType(QuantityStepper), findsNothing);
  });

  testWidgets('a row with a quantity shows the count instead of add', (
    tester,
  ) async {
    await tester.pumpWidget(_host(quantity: 2, onQuantityChanged: (_) {}));
    await tester.pumpAndSettle();
    expect(find.byType(QuantityStepper), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Shawarma'), findsOneWidget);
  });

  testWidgets('the stepper reports the next and previous quantity', (
    tester,
  ) async {
    final values = <int>[];
    await tester.pumpWidget(_host(quantity: 2, onQuantityChanged: values.add));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.tap(find.byIcon(Icons.remove_rounded));
    await tester.pumpAndSettle();
    expect(values, [3, 1]);
  });

  testWidgets('the row clears to zero, not stuck at one', (tester) async {
    final values = <int>[];
    await tester.pumpWidget(_host(quantity: 1, onQuantityChanged: values.add));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.remove_rounded));
    await tester.pumpAndSettle();
    expect(values, [0]);
  });
}
