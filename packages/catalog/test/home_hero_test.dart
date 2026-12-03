import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:catalog/src/presentation/widgets/home_hero.dart';
import 'package:catalog/src/presentation/widgets/promo_carousel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

  const promo = Promo(
    badgeEn: 'A',
    badgeAr: 'أ',
    titleEn: 'One',
    titleAr: 'واحد',
    subtitleEn: 'x',
    subtitleAr: 'س',
  );

  Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

  Finder dots() => find.byWidgetPredicate(
    (w) =>
        w is Container &&
        w.decoration is BoxDecoration &&
        (w.decoration! as BoxDecoration).shape == BoxShape.circle,
  );

  testWidgets('one carousel card shows no dots, two show two', (tester) async {
    await tester.pumpWidget(host(const PromoCarousel(promos: [promo])));
    expect(dots(), findsNothing);
    await tester.pumpWidget(host(const PromoCarousel(promos: [promo, promo])));
    expect(dots(), findsNWidgets(2));
  });

  testWidgets('a home with nothing to lead with renders no hero', (
    tester,
  ) async {
    const empty = HomeData(
      addressEn: 'a',
      addressAr: 'أ',
      cartItemCount: 0,
      activeOrder: null,
      lastOrder: null,
      promos: [],
      categories: [],
      vendors: [],
    );
    expect(empty.hero, HomeHeroKind.none);
    await tester.pumpWidget(host(const HomeHero(data: empty)));
    expect(tester.getSize(find.byType(HomeHero)), Size.zero);
  });
}
