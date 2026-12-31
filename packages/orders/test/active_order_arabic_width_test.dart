import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/src/presentation/widgets/meta_line.dart';
import 'package:test_harness/test_harness.dart';

/// The order card's meta line at the widths Ali's customers actually hold, in
/// both languages.
///
/// Two defects a customer read found on the shipped build: the payment line
/// broke "الدفع عند الاستلام" so "الاستلام" sat alone on its own line, and the
/// separator ended up at a line edge - first at the end of one line, then, when
/// it was glued to the word after it, at the start of the next. The line is now
/// drawn whole while it fits and as plain segments when it does not, so no
/// separator can reach either edge; this pins that, and the payment phrase in
/// one piece, at 320 and 360 in English and Arabic.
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

  Future<void> pumpAt(WidgetTester tester, Size size, Locale locale) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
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

  /// Every line the meta draws, read from the boxes the paragraph actually
  /// laid out: no separator at either end. The boxes are the rendered ones, not
  /// a second layout at some other width, because a second layout can break
  /// where the screen did not.
  void expectNoSeparatorAtAnEdge() {
    final paragraphs = find
        .byType(RichText)
        .evaluate()
        .map((element) => element.renderObject)
        .whereType<RenderParagraph>()
        .where((paragraph) => paragraph.text.toPlainText().contains('·'))
        .toList();
    expect(paragraphs, isNotEmpty, reason: 'the meta line is not on screen');
    for (final paragraph in paragraphs) {
      final text = paragraph.text.toPlainText();
      final rtl = paragraph.textDirection == TextDirection.rtl;
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: text.length),
      );
      expect(boxes, isNotEmpty);
      // one box per run; a line is the boxes that share a top
      final lines = <double, List<TextBox>>{};
      for (final box in boxes) {
        lines.putIfAbsent(box.top, () => []).add(box);
      }
      for (final line in lines.values) {
        final start = rtl ? line.last : line.first;
        final end = rtl ? line.first : line.last;
        for (final edge in [
          Offset(rtl ? start.right - 1 : start.left + 1,
              (start.top + start.bottom) / 2),
          Offset(rtl ? end.left + 1 : end.right - 1,
              (end.top + end.bottom) / 2),
        ]) {
          final offset = paragraph
              .getPositionForOffset(edge)
              .offset
              .clamp(0, text.length - 1);
          expect(
            text.substring(offset, offset + 1).trim(),
            isNot('·'),
            reason: 'the separator sits at a line edge: $text',
          );
        }
      }
    }
  }

  /// The stacked case the edge guard cannot see: a stacked meta line carries
  /// no separator at all, so the assertion above skips it. Three segments, none
  /// of them a separator, is what "stacked" is supposed to look like.
  void expectStackedWithNoSeparator() {
    final segments = find
        .descendant(
          of: find.byType(MetaLine),
          matching: find.byType(Text),
        )
        .evaluate()
        .map((element) => (element.widget as Text).data ?? '')
        .toList();
    expect(
      segments,
      hasLength(3),
      reason: 'the meta line did not stack: $segments',
    );
    expect(
      segments.where((segment) => segment.contains('·')),
      isEmpty,
      reason: 'a stacked line kept its separator: $segments',
    );
  }

  for (final locale in const [Locale('en'), Locale('ar')]) {
    for (final size in const [Size(320, 640), Size(360, 800)]) {
      final width = size.width.toInt();
      testWidgets('the ${locale.languageCode} order card holds at $width dp', (
        tester,
      ) async {
        await pumpAt(tester, size, locale);

        // a RenderFlex overflow is reported as an exception in a widget test
        expect(tester.takeException(), isNull);
        expectNoSeparatorAtAnEdge();

        // at 320 the line cannot fit, so it must be three plain segments. This
        // is the half of the guard the separator probe cannot reach.
        if (width == 320) expectStackedWithNoSeparator();

        // the payment phrase is one run, with the non-breaking spaces that keep
        // it whole: it can move to its own line, but it cannot be split
        final payment = locale.languageCode == 'ar'
            ? 'الدفع\u00A0عند\u00A0الاستلام'
            : 'cash on delivery';
        expect(find.textContaining(payment), findsOneWidget);

        // the render Ali reads: the whole card at this width, in this language
        await expectLater(
          find.byType(OrdersBody),
          matchesGoldenFile('goldens/active_order_${locale.languageCode}_$width.png'),
        );
      });
    }
  }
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
