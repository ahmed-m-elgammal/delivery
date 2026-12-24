import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:test_harness/test_harness.dart';

/// The browse tiles and the vendor card lines Ali approved on the home
/// mockups (Telegram 84150019 and 84213502).
void main() {
  Vendor vendor(
    String id, {
    String? typeCode,
    VendorStatus status = VendorStatus.open,
    List<String> tags = const [],
  }) => Vendor(
    id: id,
    nameEn: 'V$id',
    nameAr: 'V$id',
    typeEn: '',
    typeAr: '',
    typeCode: typeCode,
    etaMinMinutes: 10,
    etaMaxMinutes: 20,
    deliveryFeePiasters: 2500,
    status: status,
    hoursLineEn: 'Opens 7:00 AM',
    hoursLineAr: 'يفتح 7:00 ص',
    categoriesEn: tags,
    categoriesAr: tags,
    fleet: DeliveryFleet.marketak,
  );

  test('each tile is one backend type code', () {
    expect(HomeCategory.restaurants.typeCodes, ['restaurant']);
    expect(HomeCategory.market.typeCodes, ['market']);
    expect(HomeCategory.supermarket.typeCodes, ['supermarket']);
    expect(HomeCategory.store.typeCodes, ['store']);
  });

  test('the row is the four types, in order, one tile each', () {
    expect(HomeCategory.tilesFor([
      vendor('s', typeCode: 'store'),
      vendor('m', typeCode: 'market'),
      vendor('su', typeCode: 'supermarket'),
      vendor('r', typeCode: 'restaurant'),
    ]), HomeCategory.browseRow);
  });

  test('a tile is drawn only while one of its vendors is open', () {
    final tiles = HomeCategory.tilesFor([
      vendor('a', typeCode: 'restaurant'),
      vendor('b', typeCode: 'store', status: VendorStatus.closed),
    ]);
    expect(tiles, [HomeCategory.restaurants]);
    expect(HomeCategory.tilesFor(const []), isEmpty);
    expect(HomeCategory.tilesFor([vendor('c', typeCode: 'supermarket')]), [
      HomeCategory.supermarket,
    ]);
  });

  test(
    'food tiles follow real bilingual names and never add closed-only matches',
    () {
      final pizza = vendor('pizza', typeCode: 'restaurant', tags: ['  بيتزا ']);
      final crepes = vendor(
        'crepes',
        typeCode: 'restaurant',
        tags: ['Crepes and rolls'],
      );
      final fattah = vendor(
        'fattah',
        typeCode: 'restaurant',
        tags: ['Family fattah'],
      );
      final starters = vendor(
        'starters',
        typeCode: 'restaurant',
        tags: ['المقبلات'],
      );
      final closed = vendor(
        'closed',
        status: VendorStatus.closed,
        tags: ['Starters'],
      );
      final sandwich = vendor('sandwich', tags: ['Pizza sandwiches']);
      expect(HomeCategory.tilesFor([closed, sandwich]), isEmpty);
      // a menu-name entry filters a list but no longer earns a row tile
      expect(HomeCategory.tilesFor([pizza, crepes, fattah, starters]), [
        HomeCategory.restaurants,
      ]);
      expect(HomeCategory.pizza.covers(sandwich), isFalse);
      expect(HomeCategory.starters.covers(closed), isTrue);
    },
  );

  test('a chosen tile narrows the list and keeps the other tile', () async {
    final vm = HomeViewModel(repository: const FakeCatalogRepository());
    await vm.load();
    expect(vm.browseTiles, [HomeCategory.restaurants, HomeCategory.market]);

    vm.selectCategory(HomeCategory.market);
    expect(vm.selectedCategory, HomeCategory.market);
    expect(vm.data!.vendors.map((v) => v.id), ['zaghloul']);
    // the tiles stay whole, so the other one can still be chosen
    expect(vm.browseTiles, [HomeCategory.restaurants, HomeCategory.market]);
    expect(vm.data!.cartItemCount, 2);

    // tapping the tile in force clears it
    vm.selectCategory(HomeCategory.market);
    expect(vm.selectedCategory, isNull);
    expect(vm.data!.vendors, hasLength(3));
  });

  test('a card tag line shows three tags at most, joined for reading', () {
    final v = vendor(
      'a',
      typeCode: 'restaurant',
      tags: const ['Falafel', 'Grills', 'Tagines', 'Meals'],
    );
    expect(v.tags('en'), 'Falafel · Grills · Tagines');
    expect(vendor('b', typeCode: 'restaurant').tags('en'), isEmpty);
  });

  testWidgets('tapping a tile filters the vendor list on the same screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CatalogLocalizations.localizationsDelegates,
          ...OrdersLocalizations.localizationsDelegates,
        ],
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: HomeScreen(
          repository: const FakeCatalogRepository(),
          ordersRepository: InMemoryOrdersRepository(),
        ),
      ),
    );
    // the fixture repository resolves after AppDuration.medium
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    // a vendor can sit in more than one section, so presence is the claim
    expect(find.text('Abu Tarek Restaurant'), findsWidgets);
    expect(find.text('Zaghloul Market'), findsWidgets);

    await tester.tap(find.text('Market'));
    await tester.pump();

    expect(find.text('Zaghloul Market'), findsWidgets);
    expect(find.text('Abu Tarek Restaurant'), findsNothing);

    await tester.tap(find.text('Market'));
    await tester.pump();

    expect(find.text('Abu Tarek Restaurant'), findsWidgets);
  });
}
