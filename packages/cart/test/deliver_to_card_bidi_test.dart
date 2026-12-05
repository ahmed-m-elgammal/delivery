import 'package:cart/l10n/cart_localizations.dart';
import 'package:cart/src/presentation/widgets/deliver_to_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The delivery address at the top of checkout, typed in Latin by a customer
/// reading the app in Arabic. Without isolation it reverses to
/// "Nile St, Giza 12", which is the wrong street number for the rider.
void main() {
  testWidgets('in Arabic a Latin address keeps its own order', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: const [
          ...CartLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CartLocalizations.supportedLocales,
        home: const Scaffold(
          body: DeliverToCard(
            addressLine: '12 Nile St, Giza',
            etaLine: '25 min',
          ),
        ),
      ),
    );
    // the card really is inside a right-to-left screen, or the assertion below
    // proves nothing
    expect(
      Directionality.of(tester.element(find.byType(DeliverToCard))),
      TextDirection.rtl,
    );
    final text = tester.widget<Text>(find.text('12 Nile St, Giza'));
    expect(text.textDirection, TextDirection.ltr);
  });
}
