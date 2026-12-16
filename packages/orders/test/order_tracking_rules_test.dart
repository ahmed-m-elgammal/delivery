import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

OrderPartTracking _part(
  List<String> codes, {
  List<OrderStatusStep>? flow,
  bool systemAccept = false,
}) {
  final at = DateTime(2025, 12, 3, 20);
  return OrderPartTracking(
    vendorNameEn: 'V',
    vendorNameAr: 'م',
    itemCount: 1,
    totalPiasters: 1000,
    flow: flow ?? deliveryFlow,
    events: [
      for (var i = 0; i < codes.length; i++)
        OrderStepEvent(
          code: codes[i],
          at: at.add(Duration(minutes: i)),
          // the server accepted this part at placement (0119, 0166)
          actorRole: systemAccept && codes[i] == 'accepted'
              ? OrderActorRoles.system
              : '',
        ),
    ],
  );
}

OrderTrackingDetail _detail(List<OrderPartTracking> parts) =>
    OrderTrackingDetail(
      displayId: '1',
      vendorCount: parts.length,
      itemCount: parts.length,
      totalPiasters: 1000,
      etaEn: 'about 25 min',
      etaAr: 'حوالي 25 دقيقة',
      parts: parts,
      cancelWindowMin: 5,
    );

void main() {
  final placedAt = DateTime(2025, 12, 3, 20);

  group('cancel rule (rules-v1 6.1, 6.4)', () {
    test('open inside the window while the vendor has not accepted', () {
      final detail = _detail([
        _part(['placed']),
      ]);
      expect(
        detail.cancelAvailable(placedAt.add(const Duration(minutes: 4))),
        isTrue,
      );
    });

    test('closes when the 5 minute window ends', () {
      final detail = _detail([
        _part(['placed']),
      ]);
      expect(
        detail.cancelAvailable(placedAt.add(const Duration(minutes: 5))),
        isFalse,
      );
    });

    test('single vendor: closes at acceptance, inside the window', () {
      final detail = _detail([
        _part(['placed', 'accepted']),
      ]);
      expect(
        detail.cancelAvailable(placedAt.add(const Duration(minutes: 2))),
        isFalse,
      );
    });

    test('multi-vendor: stays open while one vendor has not accepted', () {
      final detail = _detail([
        _part(['placed', 'accepted']),
        _part(['placed']),
      ]);
      expect(
        detail.cancelAvailable(placedAt.add(const Duration(minutes: 2))),
        isTrue,
      );
    });

    test('multi-vendor: closes once every vendor accepted', () {
      final detail = _detail([
        _part(['placed', 'accepted']),
        _part(['placed', 'accepted']),
      ]);
      expect(
        detail.cancelAvailable(placedAt.add(const Duration(minutes: 2))),
        isFalse,
      );
    });

    test('a part the server accepted at placement keeps the window open', () {
      // An order of items with nothing to prepare is accepted by place_order
      // itself (0119, 0166), with role 'system'. cancel_order counts that as
      // unaccepted on purpose (0120:63-69), so the app must not close the
      // window on it either.
      final detail = _detail([
        _part(['placed', 'accepted'], systemAccept: true),
      ]);
      expect(
        detail.cancelAvailable(placedAt.add(const Duration(minutes: 2))),
        isTrue,
      );
    });

    test('a server acceptance is not the vendor taking the order, but the '
        'order still reads as accepted', () {
      final part = _part(['placed', 'accepted'], systemAccept: true);
      expect(part.hasAccepted, isFalse);
      // the screen still shows where the order actually is
      expect(part.currentStep.code, 'accepted');
      expect(part.isStopped, isFalse);
    });

    test('multi-vendor: a system acceptance on one part does not close it '
        'while the other is still waiting', () {
      final detail = _detail([
        _part(['placed', 'accepted'], systemAccept: true),
        _part(['placed']),
      ]);
      expect(
        detail.cancelAvailable(placedAt.add(const Duration(minutes: 2))),
        isTrue,
      );
    });
  });

  group('status is data (schema-v1 section 4)', () {
    test('a dashboard-added step renders from the flow, not an enum', () {
      const flow = [
        OrderStatusStep(
          code: 'placed',
          position: 0,
          textKey: 'order_step_placed',
        ),
        OrderStatusStep(
          code: 'packing',
          position: 1,
          textKey: 'order_step_packing',
        ),
        OrderStatusStep(
          code: 'collected',
          position: 2,
          textKey: 'order_step_collected',
          isTerminal: true,
        ),
      ];
      final part = _part(['placed', 'packing'], flow: flow);
      expect(part.currentStep.code, 'packing');
      expect(part.timeline.map((s) => s.code), [
        'placed',
        'packing',
        'collected',
      ]);
    });

    test('a cancelled part ends its timeline on the cancel step', () {
      final part = _part(['placed', 'accepted', 'cancelled']);
      expect(part.isStopped, isTrue);
      expect(part.timeline.map((s) => s.code), [
        'placed',
        'accepted',
        'cancelled',
      ]);
    });

    test('a rejected part ends its timeline on the reject step', () {
      final part = _part(['placed', 'rejected']);
      expect(part.currentStep.kind, OrderStepKind.reject);
      expect(part.timeline.last.code, 'rejected');
    });

    test('the headline is the slowest part still moving', () {
      final detail = _detail([
        _part(['placed', 'accepted', 'preparing', 'ready']),
        _part(['placed', 'accepted']),
        _part(['placed', 'rejected']),
      ]);
      expect(detail.headlinePart.currentStep.code, 'accepted');
    });

    test('allStopped only when every part is cancelled or rejected', () {
      expect(
        _detail([
          _part(['placed', 'cancelled']),
        ]).allStopped,
        isTrue,
      );
      expect(
        _detail([
          _part(['placed', 'rejected']),
          _part(['placed']),
        ]).allStopped,
        isFalse,
      );
    });

    test('empty events fall back to the flow first step, no throw', () {
      final part = _part([]);
      expect(part.currentStep.code, 'placed');
      expect(_detail([part]).headlinePart, same(part));
      expect(_detail([part]).cancelAvailable(placedAt), isFalse);
    });
  });

  group('help links (rules-v1 6.2)', () {
    test('nothing until the support number is configured', () {
      final support = _detail([
        _part(['placed']),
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
          _part(['placed']),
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
        _detail([
          _part([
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
        _detail([
          _part(['placed', 'cancelled']),
        ]).isOver,
        isTrue,
      );
      expect(
        _detail([
          _part(['placed', 'rejected']),
        ]).isOver,
        isTrue,
      );
    });

    test('a part still moving keeps the order open', () {
      expect(
        _detail([
          _part(['placed']),
        ]).isOver,
        isFalse,
      );
      expect(
        _detail([
          _part(['placed', 'accepted']),
        ]).isOver,
        isFalse,
      );
      expect(
        _detail([
          _part(['placed', 'delivered']),
          _part(['placed', 'accepted']),
        ]).isOver,
        isFalse,
      );
    });

    test('a delivered part beside a cancelled one is over', () {
      // cancel_order touches only the parts that are not terminal
      // (0036_cancel_order.sql:78-82), so this is how a two-vendor order ends
      expect(
        _detail([
          _part(['placed', 'delivered']),
          _part(['placed', 'cancelled']),
        ]).isOver,
        isTrue,
      );
    });

    test('an order with no parts is not over', () {
      expect(_detail(const []).isOver, isFalse);
    });
  });
}
