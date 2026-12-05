import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:catalog/src/presentation/vendor_screen.dart';
import 'package:catalog/src/presentation/widgets/menu_section_chips.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';

/// The fixture repository with a fetch counter, so a pull to refresh is
/// proved by the repository being asked again.
class _CountingRepository extends FakeCatalogRepository {
  _CountingRepository();

  int vendorFetches = 0;

  @override
  Future<VendorPageData> fetchVendor(String vendorId) {
    vendorFetches++;
    return super.fetchVendor(vendorId);
  }
}

/// The chips and the first menu rows sit below the fold of the default
/// test viewport, and slivers out of view are not built: scroll them in.
Future<void> _scrollMenuIn(WidgetTester tester) async {
  await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
  await tester.pumpAndSettle();
}

Widget _host(_CountingRepository repository) => MaterialApp(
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
  ),
);

void main() {
  testWidgets('pulling down re-reads the vendor', (tester) async {
    final repository = _CountingRepository();
    await tester.pumpWidget(_host(repository));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(repository.vendorFetches, 1);

    await tester.fling(find.byType(CustomScrollView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(repository.vendorFetches, 2);
  });

  testWidgets('the section chips stay on screen while the menu scrolls', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_CountingRepository()));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await _scrollMenuIn(tester);

    expect(find.byType(MenuSectionChips), findsOneWidget);
    final pinned = tester.getTopLeft(find.byType(MenuSectionChips)).dy;

    // scrolling on by another screen leaves the chips where they were
    await _scrollMenuIn(tester);
    expect(find.byType(MenuSectionChips), findsOneWidget);
    expect(tester.getTopLeft(find.byType(MenuSectionChips)).dy, pinned);
  });

  testWidgets('a row shows the quantity already in the cart', (tester) async {
    await tester.pumpWidget(_host(_CountingRepository()));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await _scrollMenuIn(tester);
    // the fixture cart already holds one of each of two products
    expect(find.text('1'), findsWidgets);
  });
}
