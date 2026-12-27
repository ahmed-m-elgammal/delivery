import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:catalog/src/presentation/widgets/home_hero.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:shared_ui/shared_ui.dart';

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

Widget app() => MaterialApp(
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...OrdersLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: HomeScreen(
    // the payload's own live order is 1042 (FakeCustomer.live)
    repository: const FakeCatalogRepository(),
    // the orders module's read says 9001
    ordersRepository: _OrdersReadWithOneOrder(),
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
}
