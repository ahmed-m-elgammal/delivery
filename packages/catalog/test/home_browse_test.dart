import 'package:catalog/catalog.dart';
import 'package:catalog/src/data/catalog_mapper.dart';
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

  /// The `vendor_types` rows the backend serves, in the table's order.
  const types = [
    {'code': 'restaurant', 'name': {'ar': 'مطعم', 'en': 'Restaurant'}},
    {'code': 'market', 'name': {'ar': 'ماركت', 'en': 'Market'}},
    {'code': 'supermarket', 'name': {'ar': 'سوبر ماركت', 'en': 'Supermarket'}},
    {'code': 'store', 'name': {'ar': 'محل', 'en': 'Store'}},
  ];

  test('a kind is drawn only while one of its vendors is open', () {
    List<VendorKind> kinds(List<Vendor> vendors) => CatalogMapper.vendorKinds(
      types,
      vendors,
    );
    expect(
      kinds([
        vendor('a', typeCode: 'restaurant'),
        vendor('b', typeCode: 'store', status: VendorStatus.closed),
      ]).map((k) => k.code),
      ['restaurant'],
    );
    expect(kinds(const []), isEmpty);
    // the three market codes are one card, named after the first of them
    expect(kinds([vendor('c', typeCode: 'supermarket')]).map((k) => k.code), [
      'market',
    ]);
    expect(
      kinds([vendor('d', typeCode: 'store')]).single.codes,
      ['market', 'supermarket', 'store'],
    );
    // a kind the table does not carry is never invented
    expect(kinds([vendor('e', typeCode: 'pharmacy')]), isEmpty);
    // and the row keeps the table's own order, not the vendors'
    expect(
      kinds([
        vendor('f', typeCode: 'store'),
        vendor('g', typeCode: 'restaurant'),
      ]).map((k) => k.code),
      ['restaurant', 'market'],
    );
  });

  test('a chosen kind narrows the list and keeps the other card', () async {
    final vm = HomeViewModel(repository: const FakeCatalogRepository());
    await vm.load();
    expect(vm.vendorKinds.map((k) => k.code), ['restaurant', 'market']);

    final market = vm.vendorKinds.last;
    vm.selectKind(market);
    expect(vm.selectedKind?.code, 'market');
    expect(vm.data!.vendors.map((v) => v.id), ['zaghloul']);
    // the row stays whole, so the other card can still be chosen
    expect(vm.vendorKinds.map((k) => k.code), ['restaurant', 'market']);
    expect(vm.data!.cartItemCount, 2);

    // tapping the card in force clears it
    vm.selectKind(market);
    expect(vm.selectedKind, isNull);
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
