import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

import 'order_tracking_test_support.dart';

void main() {
  final placedAt = DateTime(2025, 12, 3, 20);

  group('help links (rules-v1 6.2)', () {
    test('nothing until the support number is configured', () {
      final support = trackingDetail([
        partTracking(['placed']),
      ]).support;
      expect(support.isConfigured, isFalse);
      expect(support.whatsappLink('hi'), isNull);
      expect(support.callLink, isNull);
    });

    test('opens WhatsApp with the order number text', () {
      final detail = OrderTrackingDetail(
        displayId: '1042',
        vendorCount: 1,
        itemCount: 1,
        totalPiasters: 1000,
        etaEn: '',
        etaAr: '',
        parts: [
          partTracking(['placed']),
        ],
        cancelWindowMin: 5,
        helpWhatsappNumber: '+20 100 000 0000',
      );
      final link = detail.support.whatsappLink('Help with order #1042')!;
      expect(link.host, 'wa.me');
      expect(link.path, '/201000000000');
      expect(link.queryParameters['text'], 'Help with order #1042');
      // the same number answers a call
      expect(detail.support.callLink.toString(), 'tel:+201000000000');
    });
  });


  group('current step is the furthest reached (delivery review F5)', () {
    // `order_events.at` defaults to now(), which inside one transaction is one
    // instant for every row, and deliver_dash_cycle.sh writes picked_up,
    // on_the_way and delivered in one transaction. A latest-timestamp rule
    // then rests on list order, and Dart's sort is not stable.
    OrderPartTracking atOneInstant(List<String> codes) {
      final at = DateTime(2025, 12, 3, 20, 5);
      return OrderPartTracking(
        vendorNameEn: 'V',
        vendorNameAr: 'م',
        itemCount: 1,
        totalPiasters: 1000,
        flow: deliveryFlow,
        events: [for (final code in codes) OrderStepEvent(code: code, at: at)],
      );
    }

    test('a three-way tie answers with the furthest step', () {
      final part = atOneInstant([
        'placed',
        'accepted',
        'preparing',
        'ready',
        'picked_up',
        'on_the_way',
        'delivered',
      ]);
      expect(part.currentStep.code, 'delivered');
      expect(part.currentPosition, 6);
      expect(part.isFinished, isTrue);
    });

    test('a two-way tie answers with the further step', () {
      expect(
        atOneInstant(['placed', 'picked_up', 'on_the_way']).currentStep.code,
        'on_the_way',
      );
    });

    test('the answer does not depend on the order the events arrive in', () {
      final codes = ['placed', 'picked_up', 'on_the_way', 'delivered'];
      expect(atOneInstant(codes).currentStep.code, 'delivered');
      expect(
        atOneInstant(codes.reversed.toList()).currentStep.code,
        'delivered',
      );
      expect(
        atOneInstant(['on_the_way', 'delivered', 'placed', 'picked_up'])
            .currentStep
            .code,
        'delivered',
      );
    });

    test('a retried earlier step landing later does not move it backwards', () {
      final at = DateTime(2025, 12, 3, 20, 5);
      final part = OrderPartTracking(
        vendorNameEn: 'V',
        vendorNameAr: 'م',
        itemCount: 1,
        totalPiasters: 1000,
        flow: deliveryFlow,
        events: [
          OrderStepEvent(code: 'preparing', at: at),
          OrderStepEvent(
            code: 'accepted',
            at: at.add(const Duration(minutes: 3)),
          ),
        ],
      );
      expect(part.currentStep.code, 'preparing');
    });
  });


  group('a finished order (delivery review F2)', () {
    test('delivered, cancelled and rejected orders are over', () {
      expect(
        trackingDetail([
          partTracking([
            'placed',
            'accepted',
            'preparing',
            'ready',
            'picked_up',
            'on_the_way',
            'delivered',
          ]),
        ]).isOver,
        isTrue,
      );
      expect(
        trackingDetail([
          partTracking(['placed', 'cancelled']),
        ]).isOver,
        isTrue,
      );
      expect(
        trackingDetail([
          partTracking(['placed', 'rejected']),
        ]).isOver,
        isTrue,
      );
    });

    test('a part still moving keeps the order open', () {
      expect(
        trackingDetail([
          partTracking(['placed']),
        ]).isOver,
        isFalse,
      );
      expect(
        trackingDetail([
          partTracking(['placed', 'accepted']),
        ]).isOver,
        isFalse,
      );
      expect(
        trackingDetail([
          partTracking(['placed', 'delivered']),
          partTracking(['placed', 'accepted']),
        ]).isOver,
        isFalse,
      );
    });

    test('a delivered part beside a cancelled one is over', () {
      // cancel_order touches only the parts that are not terminal
      // (0036_cancel_order.sql:78-82), so this is how a two-vendor order ends
      expect(
        trackingDetail([
          partTracking(['placed', 'delivered']),
          partTracking(['placed', 'cancelled']),
        ]).isOver,
        isTrue,
      );
    });

    test('an order with no parts is not over', () {
      expect(trackingDetail(const []).isOver, isFalse);
    });
  });
}
