import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:core/core.dart';
import 'package:catalog/src/presentation/widgets/home_hero.dart';
import 'package:catalog/src/presentation/widgets/vendor_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

/// The screen's own wiring, not a view model handed to it.
///
/// The home carries a copy of the live order inside its payload and also reads
/// the orders module once, through the same view model the Orders tab uses.
/// When the screen builds its HomeViewModel without `orders:`, the copy in the
/// payload is all it has, and the customer reads a stale order on the card.
/// Every other test builds the view model by hand with the arguments already
/// passed, so none of them can see that.
///
/// The two reads are made to disagree here: the payload says 1042, the orders
/// read says 9001, and the card has to show the orders read.
class _OrdersReadWithOneOrder extends InMemoryOrdersRepository {
  @override
  Future<OrdersData> fetchOrders() async => const OrdersData(
    activeOrder: ActiveOrderSummary(
      displayId: '9001',
      statusCode: 'preparing',
      vendorCount: 1,
      itemCount: 2,
      payment: PaymentMethod.cashOnDelivery,
      totalPiasters: 5000,
    ),
    pastOrders: [],
  );
}

/// An orders read that answers, slowly, with nothing on its way: the customer
/// is on the home before the read lands, and once it does there is no card.
class _OrdersReadWithNothingLive extends InMemoryOrdersRepository {
  @override
  Future<OrdersData> fetchOrders() async {
    await Future<void>.delayed(const Duration(seconds: 2));
    return const OrdersData(activeOrder: null, pastOrders: []);
  }
}

/// The same home with nothing to lead it: no live order, no last order and no
/// promo, so once the orders read answers the hero has nothing to draw.
class _QuietHome extends FakeCatalogRepository {
  const _QuietHome();

  @override
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) async {
    final base = await super.fetchHome(nearLat: nearLat, nearLon: nearLon);
    return HomeData(
      addressEn: base.addressEn,
      addressAr: base.addressAr,
      cartItemCount: base.cartItemCount,
      activeOrder: null,
      lastOrder: null,
      promos: const [],
      vendors: base.vendors,
      vendorKinds: base.vendorKinds,
    );
  }
}

Widget app({OrdersRepository? orders, CatalogRepository? catalog}) =>
    MaterialApp(
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...OrdersLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: HomeScreen(
    // the payload's own live order is 1042 (FakeCustomer.live)
    repository: catalog ?? const FakeCatalogRepository(),
    // the orders module's read says 9001
    ordersRepository: orders ?? _OrdersReadWithOneOrder(),
    cartRepository: InMemoryCartRepository.fixture(),
    profileTabBuilder: (_) => const Text('profile tab'),
  ),
);

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the home hero shows the order the orders read returned, not the '
      'copy in the home payload', (tester) async {
    await tester.pumpWidget(app());
    await settle(tester);

    final hero = find.byType(HomeHero);
    expect(hero, findsOneWidget);

    // what a customer reads on the card is the orders read's number
    expect(
      find.descendant(of: hero, matching: find.textContaining('9001')),
      findsOneWidget,
      reason: 'the hero must draw the live order the orders module returned',
    );
    // and the home payload's stale copy is nowhere on the card
    expect(
      find.descendant(of: hero, matching: find.textContaining('1042')),
      findsNothing,
      reason: 'the home payload carries a copy of the order; the card must not '
          'read it when the orders read has answered',
    );
  });

  testWidgets('the hero holds a card slot until the orders read answers, then '
      'gives it back', (tester) async {
    await tester.pumpWidget(
      app(catalog: const _QuietHome(), orders: _OrdersReadWithNothingLive()),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // the read is still open: the card's space is already taken, so the list
    // does not move when it lands
    expect(
      tester.getSize(find.byType(HomeHero)).height,
      greaterThanOrEqualTo(AppSize.promoCard),
      reason: 'the home reserves the hero slot while the orders read is open',
    );

    // the read answers with nothing live: the space goes back and the list
    // moves up into it, which is what a customer sees as "no gap under the
    // header" rather than as an empty card-sized hole
    final listTopBefore = tester.getTopLeft(find.byType(VendorCard).first).dy;
    await tester.pump(const Duration(seconds: 3));
    final listTopAfter = tester.getTopLeft(find.byType(VendorCard).first).dy;
    expect(
      listTopAfter,
      lessThan(listTopBefore),
      reason: 'with nothing on its way the hero must give the space back and '
          'let the list up, instead of leaving a card-sized gap',
    );
  });
}
