import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

/// The Arabic order card at the widths Ali's customers actually hold.
///
/// Two defects a customer read found on the shipped build: the payment line
/// broke "الدفع عند الاستلام" so "الاستلام" sat alone on its own line, and at
/// 320 the status word dropped to a second line leaving the "·" dangling at
/// the end of the first. The Arabic sentence now glues the separator to the
/// word that follows it and keeps the payment phrase in one piece, so this
/// test pins both: nothing overflows, and the phrase is never split.
void main() {
  setUpAll(loadBrandFonts);

  ActiveOrderSummary codOrder() => const ActiveOrderSummary(
    displayId: '1042',
    statusCode: 'preparing',
    vendorCount: 1,
    itemCount: 3,
    payment: PaymentMethod.cashOnDelivery,
    partsDelivered: 0,
    bagsArriving: 1,
  );

  Future<void> pumpAt(WidgetTester tester, Size size) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...OrdersLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: OrdersLocalizations.supportedLocales,
        home: Scaffold(body: OrdersBody(repository: _OneActiveOrder(codOrder()))),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  for (final size in const [Size(320, 640), Size(360, 800)]) {
    testWidgets('the Arabic order card holds at ${size.width.toInt()} dp', (
      tester,
    ) async {
      await pumpAt(tester, size);

      // a RenderFlex overflow is reported as an exception in a widget test
      expect(tester.takeException(), isNull);

      // the payment phrase is one run, with the non-breaking spaces that keep
      // it whole: it can move to its own line, but it cannot be split
      final metaFinder = find.textContaining('الدفع\u00A0عند\u00A0الاستلام');
      expect(metaFinder, findsOneWidget);
      final meta = tester.widget<Text>(metaFinder).data ?? '';
      expect(meta, contains('الدفع\u00A0عند\u00A0الاستلام'));
      // and the separator never ends the line: it is glued to what follows
      expect(meta, isNot(contains('· ')));

      // no separator may begin a line either: a wrapped line that starts with
      // the bullet reads as a stray dot, which is the defect this branch is
      // fixing, only moved from the end of one line to the start of the next
      final paragraph = tester.renderObject<RenderParagraph>(metaFinder);
      final painter = TextPainter(
        text: TextSpan(text: meta, style: paragraph.text.style),
        textDirection: TextDirection.rtl,
      )..layout(maxWidth: paragraph.size.width);
      final lines = painter.computeLineMetrics();
      expect(lines.length, greaterThan(0));
      for (final line in lines) {
        final first = painter.getPositionForOffset(Offset(0, line.baseline));
        final end = (first.offset + 1).clamp(0, meta.length);
        final char = meta.substring(first.offset, end);
        expect(char, isNot('·'), reason: 'a line starts with the separator: $meta');
      }
      painter.dispose();

      // the render Ali reads: the whole card at this width, in Arabic
      await expectLater(
        find.byType(OrdersBody),
        matchesGoldenFile('goldens/active_order_ar_${size.width.toInt()}.png'),
      );
    });
  }

  testWidgets('the separator is glued to the word after it in the title', (
    tester,
  ) async {
    await pumpAt(tester, const Size(320, 640));
    final title = find.textContaining('طلب رقم 1042');
    expect(title, findsOneWidget);
    final text = tester.widget<Text>(title).data ?? '';
    expect(text, contains('·\u00A0'));
    expect(text, isNot(contains('· ')));
  });
}

/// One in-flight order and no history, so the active card is the only thing
/// on screen.
class _OneActiveOrder implements OrdersRepository {
  _OneActiveOrder(this.order);

  final ActiveOrderSummary order;
  final ValueNotifier<int> _revision = ValueNotifier<int>(0);

  @override
  ValueListenable<int> get revision => _revision;

  @override
  Future<OrdersData> fetchOrders() async =>
      OrdersData(activeOrder: order, pastOrders: const []);

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) =>
      throw UnimplementedError('this fixture never places an order');

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => null;

  @override
  Future<void> cancelOrder() async {}
}
