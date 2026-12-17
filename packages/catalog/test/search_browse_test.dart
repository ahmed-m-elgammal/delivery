import 'dart:async';

import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

class _PendingSearch implements DishSearchRepository {
  final response = Completer<List<DishHit>>();

  @override
  Future<List<DishHit>> search(String query, {bool openOnly = false}) =>
      response.future;
}

Future<void> _open(
  WidgetTester tester, {
  List<Vendor> vendors = const [FakeCatalogRepository.fixtureVendor],
  DishSearchRepository repository = const FakeDishSearchRepository(),
  InMemoryCartRepository? cart,
  ValueChanged<String>? onOpenVendor,
}) => tester.pumpWidget(
  MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: CatalogLocalizations.localizationsDelegates,
    supportedLocales: CatalogLocalizations.supportedLocales,
    home: SearchScreen(
      repository: repository,
      vendors: vendors,
      onOpenVendor: onOpenVendor ?? (_) {},
      cart: cart?.cart,
      onViewCart: cart == null ? null : () {},
    ),
  ),
);

void main() {
  testWidgets('a real catalogue chip finds its vendor and can open it', (
    tester,
  ) async {
    final opened = <String>[];
    await _open(tester, onOpenVendor: opened.add);
    final chips = find.byType(AppChipRow);
    expect(chips, findsOneWidget);
    expect(find.text('Abu Tarek Restaurant'), findsNothing);
    await tester.tap(find.descendant(of: chips, matching: find.text('Grills')));
    await tester.pumpAndSettle();
    expect(find.byType(AppEmptyState), findsNothing);
    expect(find.text('Abu Tarek Restaurant'), findsOneWidget);
    await tester.tap(find.text('Abu Tarek Restaurant'));
    expect(opened, ['abu-tarek']);
  });

  testWidgets(
    'one character leaves real categories usable until search starts',
    (tester) async {
      await _open(tester);
      await tester.enterText(find.byType(TextField), 'g');
      await tester.pump();
      final row = find.byType(AppChipRow);
      expect(row, findsOneWidget);
      expect(find.byType(AppSpinner), findsNothing);
      await tester.tap(find.descendant(of: row, matching: find.text('Grills')));
      await tester.pumpAndSettle();
      expect(find.text('Abu Tarek Restaurant'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    },
  );

  testWidgets('refining a typed query keeps its existing results visible', (
    tester,
  ) async {
    await _open(tester);
    final field = find.byType(TextField);
    await tester.enterText(field, 'chicken');
    for (var step = 0; step < 6; step++) {
      await tester.pump(AppDuration.medium);
    }
    expect(find.text('Grilled chicken'), findsWidgets);
    await tester.enterText(field, 'chicken shaw');
    await tester.pump();
    expect(find.text('Grilled chicken'), findsWidgets);
    expect(find.byType(AppSpinner), findsNothing);
    for (var step = 0; step < 6; step++) {
      await tester.pump(AppDuration.medium);
    }
    expect(find.text('Grilled chicken'), findsNothing);
    expect(find.text('Chicken shawarma'), findsWidgets);
  });

  testWidgets('no source categories means no fabricated chips', (tester) async {
    await _open(tester, vendors: const []);
    expect(find.byType(AppChipRow), findsNothing);
    expect(find.byType(AppEmptyState), findsOneWidget);
    await tester.tap(find.text('Type a search'));
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
      isTrue,
    );
  });

  testWidgets('loading and failure never say the search is empty', (
    tester,
  ) async {
    final search = _PendingSearch();
    await _open(tester, repository: search);
    await tester.enterText(find.byType(TextField), 'chicken');
    await tester.pump(AppDuration.medium);
    expect(find.byType(AppChipRow), findsNothing);
    expect(find.byType(AppSpinner), findsOneWidget);
    expect(find.byType(AppEmptyState), findsNothing);
    search.response.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(find.byType(AppChipRow), findsNothing);
    expect(find.byType(AppSpinner), findsNothing);
    expect(find.byType(AppErrorState), findsOneWidget);
    expect(find.byType(AppEmptyState), findsNothing);
  });

  testWidgets('search again clears the query and makes categories usable', (
    tester,
  ) async {
    final search = _PendingSearch();
    await _open(tester, repository: search);
    await tester.enterText(find.byType(TextField), 'zz');
    await tester.pump(AppDuration.medium);
    search.response.complete([]);
    await tester.pumpAndSettle();
    expect(find.text('Nothing found'), findsOneWidget);
    expect(find.byType(AppChipRow), findsNothing);
    await tester.tap(find.text('Search again'));
    await tester.pumpAndSettle();
    expect(find.byType(AppChipRow), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  testWidgets(
    'badge reacts to repository adds and removes, without re-pumping the screen',
    (tester) async {
      final cart = InMemoryCartRepository();
      final vendor = FakeCatalogRepository.fixtureVendor;
      final page = (await tester.runAsync(
        () => const FakeCatalogRepository().fetchVendor(vendor.id),
      ))!;
      final product = page.products.first;
      await _open(tester, cart: cart);
      expect(find.byType(Badge), findsNothing);
      cart.addItem(vendor, product, quantity: 2);
      await tester.pumpAndSettle();
      final badge = find.descendant(
        of: find.byType(Badge),
        matching: find.byType(Text),
      );
      expect(tester.widget<Text>(badge).data, '2');
      cart.setQuantity(vendor.id, cart.parts.value.single.lines.single.key, 1);
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(badge).data, '1');
      cart.setQuantity(vendor.id, cart.parts.value.single.lines.single.key, 0);
      await tester.pumpAndSettle();
      expect(find.byType(Badge), findsNothing);
      expect(find.byTooltip('View cart'), findsOneWidget);
    },
  );
}
