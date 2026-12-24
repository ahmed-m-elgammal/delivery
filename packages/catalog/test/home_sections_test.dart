import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<HomeData> load() async {
    final vm = HomeViewModel(repository: const FakeCatalogRepository());
    await vm.load();
    return vm.data!;
  }

  test(
    'popular near you ranks by orders in the window, busiest first',
    () async {
      final data = await load();
      final ids = data.popularVendors.map((v) => v.id).toList();
      expect(ids, ['abu-tarek', 'zaghloul', 'nour-bakery']);
    },
  );

  test('vendors with no recent orders are not popular', () async {
    final data = await load();
    final quiet = HomeData(
      addressEn: '',
      addressAr: '',
      cartItemCount: 0,
      activeOrder: null,
      lastOrder: null,
      promos: const [],
      vendors: [
        for (final v in data.vendors)
          Vendor(
            id: v.id,
            nameEn: v.nameEn,
            nameAr: v.nameAr,
            typeEn: v.typeEn,
            typeAr: v.typeAr,
            etaMinMinutes: v.etaMinMinutes,
            etaMaxMinutes: v.etaMaxMinutes,
            deliveryFeePiasters: v.deliveryFeePiasters,
            status: v.status,
            hoursLineEn: v.hoursLineEn,
            hoursLineAr: v.hoursLineAr,
            categoriesEn: v.categoriesEn,
            categoriesAr: v.categoriesAr,
            fleet: v.fleet,
          ),
      ],
    );
    expect(quiet.popularVendors, isEmpty);
    expect(quiet.newVendors, isEmpty);
  });

  test('new vendors and open now follow the vendor flags', () async {
    final data = await load();
    expect(data.newVendors.map((v) => v.id), ['nour-bakery']);
    // busy counts as open, closed is left out (Ali 52401086)
    expect(data.openNowVendors.map((v) => v.id), ['abu-tarek', 'zaghloul']);
  });

  Vendor vendor(int n, {VendorStatus status = VendorStatus.open}) => Vendor(
    id: 'v$n',
    nameEn: 'V$n',
    nameAr: 'V$n',
    typeEn: '',
    typeAr: '',
    etaMinMinutes: 10,
    etaMaxMinutes: 20,
    deliveryFeePiasters: 1000,
    status: status,
    hoursLineEn: '',
    hoursLineAr: '',
    categoriesEn: const [],
    categoriesAr: const [],
    fleet: DeliveryFleet.vendor,
    recentOrders: 10 + n,
    isNew: true,
  );

  test('a closed vendor still lists, below the open ones', () {
    final data = HomeData(
      addressEn: '',
      addressAr: '',
      cartItemCount: 0,
      activeOrder: null,
      lastOrder: null,
      promos: const [],
      vendors: [
        vendor(1),
        vendor(2, status: VendorStatus.closed),
      ],
    );
    expect(data.popularVendors.map((v) => v.id), ['v1', 'v2']);
  });

  test('Popular and New hold 3, Open now lists every open vendor', () {
    final data = HomeData(
      addressEn: '',
      addressAr: '',
      cartItemCount: 0,
      activeOrder: null,
      lastOrder: null,
      promos: const [],
      vendors: [
        for (var n = 1; n <= 5; n++) vendor(n),
        vendor(6, status: VendorStatus.closed),
      ],
    );
    // closed vendors sort to the bottom of the section (Ali 84150019,
    // point 4), so the closed v6 with the most orders is not in the top 3
    expect(data.popularVendors, hasLength(homeSectionSize));
    expect(data.popularVendors.map((v) => v.id), ['v5', 'v4', 'v3']);
    expect(data.newVendors, hasLength(homeSectionSize));
    expect(data.openNowVendors.map((v) => v.id), [
      'v1',
      'v2',
      'v3',
      'v4',
      'v5',
    ]);
  });

  test('a closed shop nobody has ordered from still has a place on home', () {
    // the case that made eleven live shops invisible: no recent orders, not
    // flagged new, and closed, so Popular, New and Open now all left it out
    final quiet = Vendor(
      id: 'quiet',
      nameEn: 'Quiet',
      nameAr: 'Quiet',
      typeEn: '',
      typeAr: '',
      etaMinMinutes: 10,
      etaMaxMinutes: 20,
      deliveryFeePiasters: 1000,
      status: VendorStatus.closed,
      hoursLineEn: 'Opens 7:00 AM',
      hoursLineAr: 'يفتح 7:00 ص',
      categoriesEn: const [],
      categoriesAr: const [],
      fleet: DeliveryFleet.marketak,
    );
    final data = HomeData(
      addressEn: '',
      addressAr: '',
      cartItemCount: 0,
      activeOrder: null,
      lastOrder: null,
      promos: const [],
      vendors: [vendor(1), quiet],
    );
    expect(data.popularVendors.map((v) => v.id), ['v1']);
    expect(data.newVendors.map((v) => v.id), ['v1']);
    expect(data.openNowVendors.map((v) => v.id), ['v1']);
    // and the one section that keeps it
    expect(data.closedNowVendors.map((v) => v.id), ['quiet']);
  });
}
