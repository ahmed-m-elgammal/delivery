import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

/// The home header as the address selector (Ali 84150019 point 1): the tap
/// reaches the view model, and the address the customer picks is the one the
/// header then shows.
void main() {
  testWidgets('tapping the header shows the address the customer picked', (
    tester,
  ) async {
    final vm = HomeViewModel(
      repository: const FakeCatalogRepository(),
      addressLoader: () async => 'El Salam St, Al Arish',
      addressPicker: () async => '4 Port Said St, Arish',
    );
    addTearDown(vm.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...CatalogLocalizations.localizationsDelegates,
          ...OrdersLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: HomeScreen(
          repository: const FakeCatalogRepository(),
          ordersRepository: InMemoryOrdersRepository(),
          viewModel: vm,
        ),
      ),
    );
    // the fixture repository answers after AppDuration.medium
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(find.text('El Salam St, Al Arish'), findsOneWidget);

    await tester.tap(find.text('El Salam St, Al Arish'));
    await tester.pump();
    await tester.pump();

    expect(find.text('4 Port Said St, Arish'), findsOneWidget);
    expect(find.text('El Salam St, Al Arish'), findsNothing);

    // the pick also re-reads the home from the new point, and the fixture
    // repository answers after AppDuration.medium: let it finish rather than
    // leaving its timer pending
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('4 Port Said St, Arish'), findsOneWidget);
  });

  testWidgets('a home with no address book has no picker behind the header', (
    tester,
  ) async {
    final vm = HomeViewModel(repository: const FakeCatalogRepository());
    addTearDown(vm.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...CatalogLocalizations.localizationsDelegates,
          ...OrdersLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: HomeScreen(
          repository: const FakeCatalogRepository(),
          ordersRepository: InMemoryOrdersRepository(),
          viewModel: vm,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    // the home data's own line is a label, not a control
    expect(
      find.ancestor(
        of: find.text('El Salam St, Al Arish'),
        matching: find.byType(InkWell),
      ),
      findsNothing,
    );
  });
}
