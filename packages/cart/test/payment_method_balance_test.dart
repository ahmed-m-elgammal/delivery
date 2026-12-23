import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'package:cart/src/presentation/widgets/payment_method_section.dart';

/// The balance as a way to pay: offered when it covers the order, drawn with
/// the figure and disabled when it does not, and absent when there is none.
Widget wrap(Widget child, Locale locale) => MaterialApp(
  locale: locale,
  theme: brandTestTheme(),
  localizationsDelegates: CartLocalizations.localizationsDelegates,
  supportedLocales: CartLocalizations.supportedLocales,
  home: Scaffold(
    body: Padding(padding: const EdgeInsets.all(16), child: child),
  ),
);

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('no balance draws no row', (tester) async {
    await tester.pumpWidget(
      wrap(const PaymentMethodSection(), const Locale('en')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Marketak balance'), findsNothing);
  });

  testWidgets('a balance that covers the order can be picked', (tester) async {
    var picked = false;
    await tester.pumpWidget(
      wrap(
        PaymentMethodSection(
          balancePiasters: 4500,
          balanceCovers: true,
          onUseBalance: (value) => picked = value,
        ),
        const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Marketak balance'), findsOneWidget);
    await tester.tap(find.text('Marketak balance'));
    await tester.pumpAndSettle();
    expect(picked, isTrue);
  });

  testWidgets('a balance that does not cover the order cannot be picked', (
    tester,
  ) async {
    var picked = false;
    await tester.pumpWidget(
      wrap(
        PaymentMethodSection(
          balancePiasters: 1500,
          balanceCovers: false,
          onUseBalance: (value) => picked = value,
        ),
        const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marketak balance'));
    await tester.pumpAndSettle();
    expect(picked, isFalse);
  });

  for (final locale in const [Locale('en'), Locale('ar')]) {
    for (final covers in const [true, false]) {
      testWidgets('frame ${locale.languageCode} covers=$covers', (tester) async {
        tester.view.physicalSize = const Size(430, 520);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          wrap(
            PaymentMethodSection(
              balancePiasters: covers ? 4500 : 1500,
              balanceCovers: covers,
              useBalance: covers,
              onUseBalance: (_) {},
            ),
            locale,
          ),
        );
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(PaymentMethodSection),
          matchesGoldenFile(
            'goldens/payment_${locale.languageCode}_${covers ? 'covers' : 'short'}.png',
          ),
        );
      });
    }
  }
}
