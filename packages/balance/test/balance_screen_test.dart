import 'package:balance/balance.dart';
import 'package:balance/balance_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// A balance with a refund, a payment and an open withdrawal, so the frame
/// shows every shape a row can take.
InMemoryBalanceRepository fixture({bool withOpenRequest = false}) {
  final now = DateTime(2026, 12, 21, 18);
  return InMemoryBalanceRepository(
    balancePiasters: 4500,
    rows: [
      BalanceEntry(
        id: 'e1',
        at: now,
        reason: BalanceReason.refundOrder,
        amountPiasters: 5000,
        orderCode: 'MK-1042',
      ),
      BalanceEntry(
        id: 'e2',
        at: now.subtract(const Duration(days: 2)),
        reason: BalanceReason.orderPayment,
        amountPiasters: -500,
        orderCode: 'MK-1051',
      ),
    ],
    withdrawals: withOpenRequest
        ? [
            BalanceWithdrawal(
              id: 'w1',
              amountPiasters: 2000,
              destination: '01012345678',
              status: 'requested',
              requestedAt: now,
            ),
          ]
        : null,
  );
}

Widget wrap(Widget child, Locale locale) => MaterialApp(
  locale: locale,
  theme: brandTestTheme(),
  localizationsDelegates: BalanceLocalizations.localizationsDelegates,
  supportedLocales: BalanceLocalizations.supportedLocales,
  home: child,
);

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('the balance and the rows it is made of', (tester) async {
    await tester.pumpWidget(
      wrap(BalanceScreen(repository: fixture()), const Locale('en')),
    );
    await tester.pumpAndSettle();
    expect(find.text('My balance'), findsOneWidget);
    expect(find.text('Refund for order MK-1042'), findsOneWidget);
    expect(find.text('Paid for order MK-1051'), findsOneWidget);
    expect(find.text('Send it to my Vodafone Cash'), findsOneWidget);
    expect(find.text('Arrives in 24 to 48 hours'), findsOneWidget);
  });

  testWidgets('asking for the money back is tracked from the request', (
    tester,
  ) async {
    final repository = fixture();
    await tester.pumpWidget(
      wrap(BalanceScreen(repository: repository), const Locale('en')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send it to my Vodafone Cash'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(AppTextField).last, '01012345678');
    await tester.tap(find.text('Send the request'));
    await tester.pumpAndSettle();
    expect(find.text('Your request is on its way'), findsOneWidget);
    expect(repository.balancePiasters, lessThan(4500));
  });

  testWidgets('a number that is not a wallet number is refused', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(BalanceScreen(repository: fixture()), const Locale('en')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send it to my Vodafone Cash'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(AppTextField).last, '0101');
    await tester.tap(find.text('Send the request'));
    await tester.pumpAndSettle();
    expect(find.text('That is not a wallet number'), findsWidgets);
  });

  for (final locale in const [Locale('en'), Locale('ar')]) {
    testWidgets('frame ${locale.languageCode}', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        wrap(BalanceScreen(repository: fixture(withOpenRequest: true)), locale),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(BalanceScreen),
        matchesGoldenFile('goldens/balance_${locale.languageCode}.png'),
      );
    });
  }
}
