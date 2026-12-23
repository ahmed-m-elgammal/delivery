import 'package:balance/balance.dart';
import 'package:balance/balance_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// A balance with a refund, a payment and, when asked for, an open withdrawal:
/// every shape a row can take, and the figure is the sum of the rows.
///
/// The sum is computed, not typed. The first version of this fixture carried a
/// balance of 45 with a pending request for 20 and no debit row for it, so the
/// frame showed a number its own statement could not explain - which is exactly
/// what a customer would be right not to trust. A fixture that can disagree
/// with its rows is a fixture that will.
InMemoryBalanceRepository fixture({
  bool withOpenRequest = false,
  bool requestSent = false,
}) {
  final now = DateTime(2026, 12, 21, 18);
  final rows = <BalanceEntry>[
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
    // the request takes the money out of the balance in the same transaction
    // that records it (0284), so its row is part of the statement, not a note
    if (withOpenRequest)
      BalanceEntry(
        id: 'e3',
        at: now,
        reason: BalanceReason.withdrawalRequested,
        amountPiasters: -2000,
        withdrawalId: 'w1',
      ),
  ];
  return InMemoryBalanceRepository(
    balancePiasters: rows.fold(0, (sum, entry) => sum + entry.amountPiasters),
    rows: rows,
    withdrawals: withOpenRequest
        ? [
            BalanceWithdrawal(
              id: 'w1',
              amountPiasters: 2000,
              destination: '01012345678',
              status: requestSent ? 'sent' : 'requested',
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

  testWidgets('a request says on its way, and says sent only once it is sent', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        BalanceScreen(repository: fixture(withOpenRequest: true)),
        const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('On its way to your wallet'), findsOneWidget);
    expect(find.text('Sent back to your wallet'), findsNothing);

    await tester.pumpWidget(
      wrap(
        BalanceScreen(
          // a new tree, so the screen reads this repository instead of keeping
          // the first one's answer
          key: UniqueKey(),
          repository: fixture(withOpenRequest: true, requestSent: true),
        ),
        const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sent back to your wallet'), findsOneWidget);
    expect(find.text('On its way to your wallet'), findsNothing);
  });

  testWidgets('an amount it cannot read is answered, not ignored', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(BalanceScreen(repository: fixture()), const Locale('en')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send it to my Vodafone Cash'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(AppTextField).first, 'abc');
    await tester.enterText(find.byType(AppTextField).last, '01012345678');
    await tester.tap(find.text('Send the request'));
    await tester.pumpAndSettle();
    expect(
      find.text('Type the amount in numbers, like 45 or 45.50'),
      findsOneWidget,
    );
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

  testWidgets('an amount typed in Arabic digits is the number he typed', (
    tester,
  ) async {
    final repository = fixture();
    await tester.pumpWidget(
      wrap(BalanceScreen(repository: repository), const Locale('ar')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('حوّلها على فودافون كاش'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(AppTextField).first, '٤٥');
    await tester.enterText(find.byType(AppTextField).last, '01012345678');
    await tester.tap(find.text('ابعت الطلب'));
    await tester.pumpAndSettle();
    expect(repository.lastAmountPiasters, 4500);
  });

  testWidgets('a pasted 1,000 is a thousand, not one', (tester) async {
    final repository = fixture();
    await tester.pumpWidget(
      wrap(BalanceScreen(repository: repository), const Locale('en')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send it to my Vodafone Cash'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(AppTextField).first, '1,000');
    await tester.enterText(find.byType(AppTextField).last, '01012345678');
    await tester.tap(find.text('Send the request'));
    await tester.pumpAndSettle();
    expect(repository.lastAmountPiasters, 100000);
  });

  testWidgets('the refusal names the one thing that is wrong', (tester) async {
    final repository = fixture()..failNext = WithdrawalFailure.badNumber;
    await tester.pumpWidget(
      wrap(BalanceScreen(repository: repository), const Locale('en')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send it to my Vodafone Cash'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(AppTextField).last, '01012345678');
    await tester.tap(find.text('Send the request'));
    await tester.pumpAndSettle();
    expect(find.text('That is not a wallet number'), findsWidgets);
  });

  testWidgets('a request that landed is not called a failure when the re-read '
      'fails', (tester) async {
    final repository = fixture();
    await tester.pumpWidget(
      wrap(BalanceScreen(repository: repository), const Locale('en')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send it to my Vodafone Cash'));
    await tester.pumpAndSettle();
    repository.failReads = true;
    await tester.enterText(find.byType(AppTextField).last, '01012345678');
    await tester.tap(find.text('Send the request'));
    await tester.pumpAndSettle();
    expect(find.text('Your request is on its way'), findsOneWidget);
    expect(
      find.text('This may be out of date. Pull down to refresh.'),
      findsOneWidget,
    );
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

  testWidgets('a number the phone refuses is never sent', (tester) async {
    final repository = fixture();
    await tester.pumpWidget(
      wrap(BalanceScreen(repository: repository), const Locale('en')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send it to my Vodafone Cash'));
    await tester.pumpAndSettle();
    // ten digits: the wallet network needs eleven, and the customer should be
    // told here rather than by a round trip that refuses him for it
    await tester.enterText(find.byType(AppTextField).last, '0101234567');
    await tester.tap(find.text('Send the request'));
    await tester.pumpAndSettle();
    expect(find.text('That is not a wallet number'), findsWidgets);
    expect(repository.lastNumber, isNull);
  });

  testWidgets('a spaced or Arabic-digit number is sent as eleven digits', (
    tester,
  ) async {
    final repository = fixture();
    await tester.pumpWidget(
      wrap(BalanceScreen(repository: repository), const Locale('ar')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('حوّلها على فودافون كاش'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(AppTextField).last, '٠١٠ ١٢٣٤ ٥٦٧٨');
    await tester.tap(find.text('ابعت الطلب'));
    await tester.pumpAndSettle();
    expect(repository.lastNumber, '01012345678');
  });

  // the refusal is the server's own answer (0305), and it has to read as the
  // one thing that is wrong in the customer's language, not as "try again"
  const refusalLines = {
    'en': {
      WithdrawalFailure.badNumber: 'That is not a wallet number',
      WithdrawalFailure.tooMuch: 'That is more than your balance',
    },
    'ar': {
      WithdrawalFailure.badNumber: 'ده مش رقم محفظة',
      WithdrawalFailure.tooMuch: 'ده أكتر من رصيدك',
    },
  };
  for (final locale in const [Locale('en'), Locale('ar')]) {
    for (final failure in const [
      WithdrawalFailure.badNumber,
      WithdrawalFailure.tooMuch,
    ]) {
      testWidgets('${failure.name} reads in ${locale.languageCode}', (
        tester,
      ) async {
        final repository = fixture()..failNext = failure;
        await tester.pumpWidget(
          wrap(BalanceScreen(repository: repository), locale),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.text(
            locale.languageCode == 'ar'
                ? 'حوّلها على فودافون كاش'
                : 'Send it to my Vodafone Cash',
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(AppTextField).last, '01012345678');
        await tester.tap(
          find.text(
            locale.languageCode == 'ar' ? 'ابعت الطلب' : 'Send the request',
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(refusalLines[locale.languageCode]![failure]!),
          findsWidgets,
        );
      });
    }
  }
}
