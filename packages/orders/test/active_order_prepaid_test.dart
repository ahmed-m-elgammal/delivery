import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

/// A prepaid order (0248: a payment method whose collects_at_door is false, the
/// wallet today). The customer has already sent the money, so the card has to
/// tell them not to hand cash to the rider as well.
void main() {
  setUpAll(loadBrandFonts);

  ActiveOrderSummary summary(PaymentMethod payment) => ActiveOrderSummary(
    displayId: '1042',
    statusCode: 'preparing',
    vendorCount: 1,
    itemCount: 3,
    payment: payment,
  );

  Future<void> pump(
    WidgetTester tester,
    ActiveOrderSummary active,
    Locale locale,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...OrdersLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: OrdersLocalizations.supportedLocales,
        home: Scaffold(body: ActiveOrderCard(order: active)),
      ),
    );
    await tester.pump();
  }

  group('the method the row carries', () {
    test('cash is cash', () {
      expect(paymentMethodFromCode('cash'), PaymentMethod.cashOnDelivery);
    });

    test('the wallet is prepaid', () {
      expect(paymentMethodFromCode('wallet'), PaymentMethod.prepaid);
    });

    test('a gateway the app has never heard of is prepaid too, so adding one '
        'needs no app change', () {
      expect(paymentMethodFromCode('paymob'), PaymentMethod.prepaid);
      expect(paymentMethodFromCode('fawry'), PaymentMethod.prepaid);
    });

    test('a row that does not say is read as cash, never as paid', () {
      expect(paymentMethodFromCode(null), PaymentMethod.cashOnDelivery);
      expect(paymentMethodFromCode(''), PaymentMethod.cashOnDelivery);
    });

    test('the mapper reads the column the gateway already selects', () {
      final row = {
        'id': 'o1',
        'derived_status': 'preparing',
        'total_payable': 21625,
        'payment_method': 'wallet',
        'order_parts': <Object>[],
      };
      expect(OrdersMapper.activeOrder(row).payment, PaymentMethod.prepaid);
      row['payment_method'] = 'cash';
      expect(
        OrdersMapper.activeOrder(row).payment,
        PaymentMethod.cashOnDelivery,
      );
    });
  });

  group('the card', () {
    testWidgets('a prepaid order tells the customer not to pay the rider', (
      tester,
    ) async {
      await pump(tester, summary(PaymentMethod.prepaid), const Locale('en'));
      expect(
        find.byKey(const Key('active_order_prepaid_note')),
        findsOneWidget,
      );
      expect(
        find.text("The money already arrived. Don't pay the rider."),
        findsOneWidget,
      );
    });

    testWidgets('and says it in Arabic', (tester) async {
      await pump(tester, summary(PaymentMethod.prepaid), const Locale('ar'));
      expect(
        find.text('الفلوس وصلت خلاص، متدفعش للمندوب.'),
        findsOneWidget,
      );
    });

    testWidgets('a cash order says nothing about paying in advance', (
      tester,
    ) async {
      await pump(
        tester,
        summary(PaymentMethod.cashOnDelivery),
        const Locale('en'),
      );
      expect(find.byKey(const Key('active_order_prepaid_note')), findsNothing);
    });
  });
}
