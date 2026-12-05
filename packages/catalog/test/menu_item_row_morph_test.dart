import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:catalog/src/presentation/widgets/menu_item_row.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// A row wired to a quantity it actually owns, the way the vendor page
/// binds it to the cart.
class _RowHost extends StatefulWidget {
  const _RowHost();

  @override
  State<_RowHost> createState() => _RowHostState();
}

class _RowHostState extends State<_RowHost> {
  int _quantity = 0;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      localizationsDelegates: CatalogLocalizations.localizationsDelegates,
      supportedLocales: CatalogLocalizations.supportedLocales,
      home: Scaffold(
        body: MenuItemRow(
          product: FakeCatalogRepository.fixtureProduct('mixed-grill'),
          quantity: _quantity,
          onAdd: () => setState(() => _quantity = 1),
          onQuantityChanged: (value) => setState(() => _quantity = value),
        ),
      ),
    );
  }
}

/// The photo corner holds the first AnimatedSwitcher in the row; the
/// stepper's slot holds the second.
Finder _photoSwitcher() => find.byType(AnimatedSwitcher).first;

/// The scale the add button is drawn at right now (not its target).
double _addButtonScale(WidgetTester tester) => tester
    .widget<ScaleTransition>(
      find
          .descendant(
            of: _photoSwitcher(),
            matching: find.byType(ScaleTransition),
          )
          .first,
    )
    .scale
    .value;

/// The opacity the add button is drawn at right now.
double _addButtonOpacity(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find
          .descendant(
            of: _photoSwitcher(),
            matching: find.byType(FadeTransition),
          )
          .first,
    )
    .opacity
    .value;

/// Width of the slot the stepper is growing into.
double _slotWidth(WidgetTester tester) => tester
    .getSize(
      find
          .descendant(
            of: find.byType(AnimatedSwitcher),
            matching: find.byType(SizeTransition),
          )
          .first,
    )
    .width;

void main() {
  tearDown(AppMotion.turnOnForTests);

  testWidgets('adding turns the add button into the stepper, not a swap', (
    tester,
  ) async {
    await tester.pumpWidget(const _RowHost());
    await tester.pumpAndSettle();
    expect(find.byType(QuantityStepper), findsNothing);
    expect(_addButtonScale(tester), 1.0);

    await tester.tap(find.byType(AppIconButton));
    await tester.pump();
    await tester.pump(AppMotion.addMorph ~/ 2);

    // mid-morph: the button is on its way out and the stepper on its way in
    expect(_addButtonScale(tester), inExclusiveRange(0, 1));
    expect(_addButtonOpacity(tester), inExclusiveRange(0, 1));
    // the slot the stepper grows into is only part open
    final growing = _slotWidth(tester);

    await tester.pumpAndSettle();
    expect(_slotWidth(tester), greaterThan(growing));
    // the add button has left the tree: one way to add, not two
    expect(find.byType(AppIconButton), findsNothing);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('with motion off the stepper is there on the next frame', (
    tester,
  ) async {
    AppMotion.turnOffForTests();
    await tester.pumpWidget(const _RowHost());
    await tester.pumpAndSettle();

    await tester.tap(find.byType(AppIconButton));
    await tester.pump();

    expect(find.byType(QuantityStepper), findsOneWidget);
    expect(find.byType(AppIconButton), findsNothing);
  });
}
