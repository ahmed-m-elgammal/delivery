import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

/// A scheduled order says its time under the address, not an ASAP estimate.
///
/// The deliver-to card drew the same "as soon as possible" line for every
/// order, so a customer who picked 7pm read a 35-45 minute promise directly
/// under the time row that said 7pm. The chosen time wins, in both languages.
void main() {
  Future<void> pump(
    WidgetTester tester, {
    required String locale,
    required DateTime? scheduledFor,
  }) => tester.pumpWidget(
    MaterialApp(
      locale: Locale(locale),
      theme: brandTestTheme(),
      localizationsDelegates: CartLocalizations.localizationsDelegates,
      supportedLocales: CartLocalizations.supportedLocales,
      home: Scaffold(
        body: DeliverToCard(
          addressLine: '12 Assiut St',
          etaLine: '35-45 min',
          scheduledFor: scheduledFor,
        ),
      ),
    ),
  );

  testWidgets('an order for now keeps the ASAP estimate', (tester) async {
    await pump(tester, locale: 'en', scheduledFor: null);
    expect(find.text('35-45 min'), findsOneWidget);
  });

  testWidgets('a scheduled order says the time, not the estimate', (
    tester,
  ) async {
    final at = DateTime(2026, 12, 26, 19);
    await pump(tester, locale: 'en', scheduledFor: at);
    expect(find.text('35-45 min'), findsNothing);
    expect(find.textContaining('Scheduled for'), findsOneWidget);
  });

  testWidgets('and says it in Arabic too', (tester) async {
    final at = DateTime(2026, 12, 26, 19);
    await pump(tester, locale: 'ar', scheduledFor: at);
    expect(find.text('35-45 min'), findsNothing);
    expect(find.textContaining('مجدول'), findsOneWidget);
  });
}
