import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';

Future<HomeData> _home(FakeCustomer customer) =>
    FakeCatalogRepository(customer: customer).fetchHome();

void main() {
  test('a live order leads the home', () async {
    final data = await _home(FakeCustomer.live);
    expect(data.hero, HomeHeroKind.activeOrder);
    expect(data.carouselPromos, data.promos);
  });

  test('a returning customer with nothing live sees the last order', () async {
    final data = await _home(FakeCustomer.returning);
    expect(data.hero, HomeHeroKind.lastOrder);
    expect(data.carouselPromos, data.promos);
  });

  test('a new customer sees the first promo, not repeated below', () async {
    final data = await _home(FakeCustomer.newcomer);
    expect(data.hero, HomeHeroKind.promo);
    expect(data.carouselPromos, data.promos.skip(1).toList());
    expect(data.carouselPromos, isNot(contains(data.promos.first)));
  });
}
