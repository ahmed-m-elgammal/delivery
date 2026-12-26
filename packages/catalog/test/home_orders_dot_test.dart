import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:shared_ui/shared_ui.dart';

/// Idea 9 (26 Dec 2026): while a bag is moving, the Orders tab carries a small
/// dot, so the customer does not have to open the tab to find out. It is read
/// from the orders module's own live order - the production home read carries
/// none - and it is the cart's own badge, so it is the shape the app already
/// uses for "look here".

Widget app({OrdersRepository? orders}) => MaterialApp(
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...OrdersLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: HomeScreen(
    repository: const FakeCatalogRepository(),
    ordersRepository: orders ?? InMemoryOrdersRepository(),
    profileTabBuilder: (_) => const Text('profile tab'),
  ),
);

/// A repository whose customer has nothing on its way: the seeded order is
/// cancelled, which is how the in-memory repository clears a live one. The
/// cancel clears the data synchronously and only its returned delay is async,
/// so this is not awaited: inside a widget test that delay only ends when the
/// test pumps time forward.
InMemoryOrdersRepository noLiveOrder() {
  final orders = InMemoryOrdersRepository();
  orders.cancelOrder();
  return orders;
}

/// The dot drawn around one tab's icon, or nothing when that tab is plain.
Finder _dotAround(IconData icon) =>
    find.ancestor(of: find.byIcon(icon), matching: find.byType(AppBadge));

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  // the fixture reads are delayed, the way real ones are
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a live order puts a dot on the Orders tab', (tester) async {
    await tester.pumpWidget(app());
    await settle(tester);
    expect(_dotAround(Icons.receipt_long_outlined), findsOneWidget);
    // and it is a dot, not a count: no number rides on it
    expect(
      find.descendant(of: find.byType(AppBadge), matching: find.text('1')),
      findsNothing,
    );
  });

  testWidgets('no live order: the tab is plain', (tester) async {
    await tester.pumpWidget(app(orders: noLiveOrder()));
    await settle(tester);
    expect(_dotAround(Icons.receipt_long_outlined), findsNothing);
    // nothing else on the bar grew a dot either
    expect(find.byType(AppBadge), findsNothing);
  });

  testWidgets('the dot is on Orders alone', (tester) async {
    await tester.pumpWidget(app());
    await settle(tester);
    expect(find.byType(AppBadge), findsOneWidget);
    expect(_dotAround(Icons.person_outline), findsNothing);
  });

  testWidgets('the selected tab carries no dot: the pill hides it', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await settle(tester);
    expect(_dotAround(Icons.receipt_long_outlined), findsOneWidget);
    await tester.tap(find.text('Orders'));
    await settle(tester);
    // selected: the filled icon is drawn plain, and no dot is left on the bar
    expect(_dotAround(Icons.receipt_long), findsNothing);
    expect(find.byType(AppBadge), findsNothing);
  });

  testWidgets('the order ending clears the dot without a pull to refresh', (
    tester,
  ) async {
    final orders = InMemoryOrdersRepository();
    await tester.pumpWidget(app(orders: orders));
    await settle(tester);
    expect(_dotAround(Icons.receipt_long_outlined), findsOneWidget);
    // the order is cancelled on the server; the repository bumps its revision,
    // which the tab's view model listens to, so no pull to refresh is needed
    orders.cancelOrder();
    await settle(tester);
    expect(_dotAround(Icons.receipt_long_outlined), findsNothing);
  });

  testWidgets('a screen reader hears what the dot means', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(app());
    await settle(tester);
    expect(
      find.bySemanticsLabel(RegExp('An order is on its way')),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('the Arabic dot is announced in Arabic', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: const [
          ...CatalogLocalizations.localizationsDelegates,
          ...OrdersLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: HomeScreen(
          repository: const FakeCatalogRepository(),
          ordersRepository: InMemoryOrdersRepository(),
          profileTabBuilder: (_) => const Text('profile tab'),
        ),
      ),
    );
    await settle(tester);
    expect(find.bySemanticsLabel(RegExp('في طلب في الطريق')), findsOneWidget);
    semantics.dispose();
  });
}
