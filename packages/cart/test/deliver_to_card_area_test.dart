import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The card draws the service area only when the backend named one.
///
/// The backend holds the city and the governorate (0054); a build that cannot
/// read them has nothing to say about where the order goes beyond the address
/// itself, and the card leaves the line out instead of falling back to a city
/// written into the app.
void main() {
  Future<void> pump(WidgetTester tester, String? etaLine) => tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      theme: brandTestTheme(),
      localizationsDelegates: CartLocalizations.localizationsDelegates,
      supportedLocales: CartLocalizations.supportedLocales,
      home: Scaffold(
        body: DeliverToCard(addressLine: '12 Assiut St', etaLine: etaLine),
      ),
    ),
  );

  testWidgets('the area the backend named is under the address', (
    tester,
  ) async {
    await pump(tester, 'Arish, North Sinai');
    expect(find.text('12 Assiut St'), findsOneWidget);
    expect(find.text('Arish, North Sinai'), findsOneWidget);
  });

  testWidgets('no area named draws no line at all', (tester) async {
    await pump(tester, 'Arish, North Sinai');
    final withLine = tester.widgetList<Text>(find.byType(Text)).length;
    await pump(tester, null);
    expect(
      tester.widgetList<Text>(find.byType(Text)).length,
      withLine - 1,
      reason: 'the card drew a line for a service area it was not given',
    );
    expect(find.text('12 Assiut St'), findsOneWidget);
  });
}
