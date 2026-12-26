import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:shared_ui/shared_ui.dart';

/// Idea 9 (26 Dec 2026): while a bag is moving, the Orders tab carries a small
/// dot, so the customer does not have to open the tab to find out. The dot is
/// driven by the same in-flight order the home card draws, and it is the cart's
/// own badge, so it is the shape the app already uses for "look here".

Widget app({FakeCustomer customer = FakeCustomer.live}) => MaterialApp(
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...OrdersLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: HomeScreen(
    repository: FakeCatalogRepository(customer: customer),
    ordersRepository: InMemoryOrdersRepository(),
    profileTabBuilder: (_) => const Text('profile tab'),
  ),
);

/// The dot drawn around one tab's icon, or nothing when that tab is plain.
Finder _dotAround(IconData icon) =>
    find.ancestor(of: find.byIcon(icon), matching: find.byType(AppBadge));

void main() {
  testWidgets('a live order puts a dot on the Orders tab', (tester) async {
    await tester.pumpWidget(app());
    await tester.pump();
    // the fixture read is delayed, the way a real one is
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(_dotAround(Icons.receipt_long_outlined), findsOneWidget);
    // and it is a dot, not a count: no number rides on it
    expect(
      find.descendant(
        of: find.byType(AppBadge),
        matching: find.text('1'),
      ),
      findsNothing,
    );
  });

  testWidgets('no live order: the tab is plain', (tester) async {
    await tester.pumpWidget(app(customer: FakeCustomer.returning));
    await tester.pump();
    // the fixture read is delayed, the way a real one is
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(_dotAround(Icons.receipt_long_outlined), findsNothing);
    // nothing else on the bar grew a dot either
    expect(find.byType(AppBadge), findsNothing);
  });

  testWidgets('the dot is on Orders alone', (tester) async {
    await tester.pumpWidget(app());
    await tester.pump();
    // the fixture read is delayed, the way a real one is
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byType(AppBadge), findsOneWidget);
    expect(_dotAround(Icons.person_outline), findsNothing);
  });

  testWidgets('a screen reader hears what the dot means', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(app());
    await tester.pump();
    // the fixture read is delayed, the way a real one is
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('An order is on its way')), findsOneWidget);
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
    await tester.pump();
    // the fixture read is delayed, the way a real one is
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('في طلب في الطريق')), findsOneWidget);
    semantics.dispose();
  });
}
