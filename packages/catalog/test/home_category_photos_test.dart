import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:catalog/src/presentation/widgets/category_tiles.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

Vendor _shop(
  String id,
  String en,
  String ar,
  List<String> categories, {
  String typeCode = 'restaurant',
  String typeEn = 'Restaurant',
  String typeAr = 'مطعم',
}) => Vendor(
      id: id,
      nameEn: en,
      nameAr: ar,
      typeEn: typeEn,
      typeAr: typeAr,
      typeCode: typeCode,
      etaMinMinutes: 20,
      etaMaxMinutes: 30,
      deliveryFeePiasters: 1500,
      status: VendorStatus.open,
      hoursLineEn: '',
      hoursLineAr: '',
      categoriesEn: categories,
      categoriesAr: const [],
      fleet: DeliveryFleet.marketak,
    );

class _FeaturedCatalogue extends FakeCatalogRepository {
  const _FeaturedCatalogue();

  @override
  Future<HomeData> fetchHome() async {
    final home = await super.fetchHome();
    return HomeData(
      addressEn: home.addressEn,
      addressAr: home.addressAr,
      cartItemCount: home.cartItemCount,
      activeOrder: null,
      lastOrder: null,
      promos: const [],
      vendors: [
        ...home.vendors,
        _shop(
          'fresh',
          'Fresh Market',
          'فريش ماركت',
          const [],
          typeCode: 'supermarket',
          typeEn: 'Supermarket',
          typeAr: 'سوبر ماركت',
        ),
        _shop(
          'bakkal',
          'El Bakkal',
          'البقال',
          const [],
          typeCode: 'store',
          typeEn: 'Store',
          typeAr: 'محل',
        ),
      ],
    );
  }
}

void main() {
  setUpAll(loadBrandFonts);

  for (final locale in [const Locale('en'), const Locale('ar')]) {
    for (final (tag, size) in [
      ('', const Size(1170, 2532)),
      ('_tablet', const Size(2502, 2532)),
    ]) {
      testWidgets('Home category photos at 3x (${locale.languageCode}$tag)', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        const repository = _FeaturedCatalogue();
        final vm = HomeViewModel(repository: repository);
        addTearDown(vm.dispose);
        await tester.runAsync(() async {
          await vm.load();
          await tester.pumpWidget(
            MaterialApp(
              locale: locale,
              theme: brandTestTheme(),
              localizationsDelegates: const [
                ...CatalogLocalizations.localizationsDelegates,
                ...OrdersLocalizations.localizationsDelegates,
              ],
              supportedLocales: CatalogLocalizations.supportedLocales,
              home: HomeScreen(
                repository: repository,
                ordersRepository: InMemoryOrdersRepository(),
                viewModel: vm,
              ),
            ),
          );
          final context = tester.element(find.byType(HomeScreen));
          await precacheImage(
            const AssetImage(
              'assets/brand/marketak_icon.png',
              package: 'shared_ui',
            ),
            context,
          );
          final images = find.descendant(
            of: find.byType(CategoryTiles),
            matching: find.byType(AppImage),
          );
          expect(images, findsNWidgets(4));
          for (final image in tester.widgetList<AppImage>(images)) {
            final provider = image.image! as AssetImage;
            final config = createLocalImageConfiguration(context);
            expect((await provider.obtainKey(config)).scale, 3);
            expect(image.fit, BoxFit.contain);
            expect(image.width, AppSize.categoryPhoto);
            await precacheImage(provider, context);
          }
          await tester.pump();
        });
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final context = tester.element(find.byType(CategoryTiles));
        final l10n = CatalogLocalizations.of(context);
        expect(find.text(l10n.categoryRestaurantsSubtitle), findsNothing);
        expect(find.text(l10n.categoryMarketSubtitle), findsNothing);
        expect(
          find.descendant(
            of: find.byType(CategoryTiles),
            matching: find.byType(AppCard),
          ),
          findsNothing,
        );
        final rightOfMarket =
            tester.getCenter(find.text(l10n.categoryRestaurants)).dx >
            tester.getCenter(find.text(l10n.categoryMarket)).dx;
        expect(rightOfMarket, locale.languageCode == 'ar');
        final rect = tester.getRect(find.byType(CategoryTiles));
        expect(rect.contains(tester.getCenter(find.text(l10n.categoryStore))), isTrue);
        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile(
            'goldens/home_category_photos_${locale.languageCode}$tag.png',
          ),
        );

        Finder photoLabel(String label) => find.descendant(
          of: find.byType(CategoryTiles),
          matching: find.text(label),
        );
        for (final (label, vendor) in [
          (l10n.categoryRestaurants, 'abu-tarek|nour-bakery'),
          (l10n.categoryMarket, 'zaghloul'),
          (l10n.categorySupermarket, 'fresh'),
          (l10n.categoryStore, 'bakkal'),
        ]) {
          await tester.tap(photoLabel(label));
          await tester.pumpAndSettle();
          expect(vm.data!.vendors.map((v) => v.id), vendor.split('|'));
        }
        await tester.tap(photoLabel(l10n.categoryStore));
        await tester.pumpAndSettle();
        expect(vm.selectedCategory, isNull);
      });
    }
  }
}
