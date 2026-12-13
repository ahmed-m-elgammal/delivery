import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

/// A guest never reaches the Profile screen, so the composition root hands the
/// guest Profile tab the legal rows to draw under its sign-in prompt (App Store
/// review 1: the policy has to be one tap away for anyone in the app). This
/// holds that seam: the tab draws what it is given for a guest, and a
/// signed-in customer's tab does not take it.
Widget app({required bool isGuest, Widget? guestLegal}) => MaterialApp(
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...OrdersLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: HomeScreen(
    repository: const FakeCatalogRepository(),
    ordersRepository: InMemoryOrdersRepository(),
    isGuest: isGuest,
    onSignIn: () {},
    guestLegal: guestLegal,
    profileTabBuilder: isGuest ? null : (_) => const Text('profile tab'),
  ),
);

void main() {
  testWidgets('a guest sees the legal rows under the sign-in prompt', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(isGuest: true, guestLegal: const Text('legal rows')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('legal rows'), findsOneWidget);
  });

  testWidgets('a guest without them still gets the sign-in prompt', (
    tester,
  ) async {
    await tester.pumpWidget(app(isGuest: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('legal rows'), findsNothing);
  });

  testWidgets('a signed-in customer keeps the Profile screen', (tester) async {
    await tester.pumpWidget(
      app(isGuest: false, guestLegal: const Text('legal rows')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('profile tab'), findsOneWidget);
    expect(find.text('legal rows'), findsNothing);
  });
}
