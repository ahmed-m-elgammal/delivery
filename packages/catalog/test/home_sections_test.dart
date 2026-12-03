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
      categories: const [],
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

  test('a section never lists more than homeSectionSize vendors', () async {
    final data = await load();
    expect(data.popularVendors.length <= homeSectionSize, isTrue);
  });
}
