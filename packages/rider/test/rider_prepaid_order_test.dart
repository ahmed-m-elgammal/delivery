import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// The prepaid order: the customer paid before the rider got there, so the
/// rider collects nothing and is owed his fee by the platform instead.
///
/// 0249 sends `collects_at_door` false and `cash_to_collect_piasters` 0. The
/// hard rule on this path is that no amount and no cash wording may survive:
/// a zero is still an amount, and "collect 0 EGP" is worse than no message.
void main() {
  setUpAll(loadBrandFonts);

  /// A card as 0249 sends it for a wallet order: paid, nothing at the door.
  Map<String, dynamic> prepaid({
    String id = 'p1',
    int cash = 18500,
    int fee = 3125,
    String status = 'ready',
  }) => card(id: id, cash: cash, fee: fee, totalPiasters: 0, status: status)
    ..['collects_at_door'] = false
    ..['payment_method'] = 'wallet';

  Future<void> pump(
    WidgetTester t,
    Map<String, dynamic> json,
    Locale locale,
  ) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...RiderLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: RiderLocalizations.supportedLocales,
        home: RiderOrderScreen(
          // A fresh State per pump: the screen builds its view model from the
          // order once, so a second frame in the same test would otherwise
          // still be showing the first order.
          key: UniqueKey(),
          order: RiderOrder.fromJson(json),
          actions: FakeActions([json]),
          onCall: (_) {},
        ),
      ),
    );
    await t.pump();
  }

  group('the flag, and what a missing one means', () {
    test('an explicit false is prepaid', () {
      expect(RiderOrder.fromJson(prepaid()).collectsAtDoor, isFalse);
    });

    test('an absent field is cash, so a cash order can never look paid', () {
      final json = card()..remove('collects_at_door');
      expect(RiderOrder.fromJson(json).collectsAtDoor, isTrue);
    });

    test('a null field is cash too', () {
      final json = card()..['collects_at_door'] = null;
      expect(RiderOrder.fromJson(json).collectsAtDoor, isTrue);
    });

    test('a cash card keeps its figure', () {
      final order = RiderOrder.fromJson(card(cash: 18500, fee: 3125));
      expect(order.collectsAtDoor, isTrue);
      expect(order.cashToCollectPiasters, 21625);
    });
  });

  group('the order screen', () {
    testWidgets('prepaid shows no amount and no cash wording, in either '
        'language', (t) async {
      for (final locale in const [Locale('en'), Locale('ar')]) {
        await pump(t, prepaid(), locale);
        expect(
          find.byKey(const Key('rider_prepaid_headline')),
          findsOneWidget,
          reason: 'the card says the order is paid: ${locale.languageCode}',
        );
        expect(find.byKey(const Key('rider_cash_headline')), findsNothing);
        expect(find.byKey(const Key('rider_fee_note')), findsNothing);
        // No figure anywhere on the screen, in either language's money format.
        expect(find.textContaining('EGP'), findsNothing);
        expect(find.textContaining('جنيه'), findsNothing);
        // Nor the label that asks him to collect: the prepaid line says he
        // will not collect, which is the opposite sentence and stays.
        expect(find.text('You collect from the customer'), findsNothing);
        expect(find.text('هتلم من العميل'), findsNothing);
      }
    });

    testWidgets('cash keeps the figure and the collect wording', (t) async {
      await pump(t, card(cash: 18500, fee: 3125), const Locale('en'));
      expect(find.byKey(const Key('rider_cash_headline')), findsOneWidget);
      expect(find.byKey(const Key('rider_prepaid_headline')), findsNothing);
      expect(find.textContaining('EGP'), findsWidgets);
    });

    testWidgets('the delivered confirmation asks for nothing on a prepaid '
        'order', (t) async {
      await pump(t, prepaid(status: 'on_the_way'), const Locale('en'));
      await t.drag(find.byType(AppSwipeConfirm), const Offset(400, 0));
      await t.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.textContaining('EGP'), findsNothing);
      expect(find.textContaining('and took'), findsNothing);
      expect(
        find.textContaining('nothing to collect'),
        findsOneWidget,
        reason: 'the prepaid body, not the cash wording with a zero in it',
      );
    });
  });

  group('the job row on the home list', () {
    test('a prepaid bag carries no figure at all', () {
      final part = RiderOrder.fromJson(prepaid());
      final cash = RiderPartCash.of(part);
      expect(cash.source, RiderJobCash.prepaid);
      expect(cash.piasters, isNull);
    });

    test('a cash bag still carries its figure', () {
      final part = RiderOrder.fromJson(card(cash: 5000, fee: 1000));
      final cash = RiderPartCash.of(part);
      expect(cash.source, RiderJobCash.door);
      expect(cash.piasters, 6000);
    });

    test('a prepaid order asks for no fee line either', () {
      final job = RiderJob(orderId: 'o1', parts: [RiderOrder.fromJson(prepaid())]);
      expect(job.prepaid, isTrue);
      expect(job.feeToCollect, isFalse);
      expect(job.feeInRow, isFalse);
    });
  });

  testWidgets('frames: the rider card, paid and cash, in both languages', (
    t,
  ) async {
    for (final locale in const [Locale('en'), Locale('ar')]) {
      final code = locale.languageCode;
      await pump(t, prepaid(), locale);
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('goldens/rider_order_prepaid_$code.png'),
      );
      await pump(t, card(), locale);
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('goldens/rider_order_cash_$code.png'),
      );
    }
  });

  testWidgets('frames: the delivered confirmation, paid, in both languages', (
    t,
  ) async {
    for (final locale in const [Locale('en'), Locale('ar')]) {
      await pump(t, prepaid(status: 'on_the_way'), locale);
      await t.drag(
        find.byType(AppSwipeConfirm),
        Offset(locale.languageCode == 'ar' ? -400 : 400, 0),
      );
      await t.pumpAndSettle();
      await expectLater(
        find.byType(AlertDialog),
        matchesGoldenFile(
          'goldens/rider_confirm_prepaid_${locale.languageCode}.png',
        ),
      );
    }
  });
}
