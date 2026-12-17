import 'package:cart/cart.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// After placing, the success state shows the total the server created the
/// order for, not the one checkout hoped for: a cash customer reads there the
/// number they will hand over. When the server's total differs from the quote,
/// the screen says so in one line instead of letting the difference pass.
void main() {
  setUpAll(loadBrandFonts);

  const phone = Size(1170, 2532);

  testWidgets('the placed order shows the total the server created', (
    tester,
  ) async {
    final en = await CartLocalizations.delegate.load(const Locale('en'));
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: phone,
      place: true,
    );

    final expected = en.orderPlacedMessageWithTotal(
      AppNumberFormat.digitsOf('1043', 'en'),
      en.moneyAmount(AppNumberFormat.egpFromPiasters(11000, 'en'), en.currencyEgp),
    );
    expect(find.text(expected), findsOneWidget);
    // the quote and the order agree here, so nothing is said about a change
    expect(find.text(en.orderPlacedTotalChanged), findsNothing);
  });

  testWidgets('a total the server set differently is said out loud, in both '
      'languages', (tester) async {
    for (final code in ['en', 'ar']) {
      final l10n = await CartLocalizations.delegate.load(Locale(code));
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(code),
          theme: brandTestTheme(),
          localizationsDelegates: CartLocalizations.localizationsDelegates,
          supportedLocales: CartLocalizations.supportedLocales,
          home: Scaffold(
            body: CartPlacedState(
              displayId: '1043',
              totalPiasters: 11200,
              quotedTotalPiasters: 11000,
              onTrack: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // the amount is the server's; the quote is never shown as the price
      final message = l10n.orderPlacedMessageWithTotal(
        AppNumberFormat.digitsOf('1043', code),
        l10n.moneyAmount(
          AppNumberFormat.egpFromPiasters(11200, code),
          l10n.currencyEgp,
        ),
      );
      expect(find.text('$message\n${l10n.orderPlacedTotalChanged}'), findsOneWidget);
    }
  });

  testWidgets('an order whose total could not be read back still says it '
      'landed', (tester) async {
    final en = await CartLocalizations.delegate.load(const Locale('en'));
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: CartLocalizations.localizationsDelegates,
        supportedLocales: CartLocalizations.supportedLocales,
        home: Scaffold(
          body: CartPlacedState(
            displayId: '1043',
            totalPiasters: null,
            onTrack: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(en.orderPlacedMessage(AppNumberFormat.digitsOf('1043', 'en'))),
      findsOneWidget,
    );
  });
}
