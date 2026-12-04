import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

OrderPartTracking _part(List<String> codes, {List<OrderStatusStep>? flow}) {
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

  group('help link (rules-v1 6.2)', () {
    test('null until the WhatsApp number is configured', () {
      expect(
        _detail([
          _part(['placed']),
        ]).helpLink('hi'),
        isNull,
      );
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
      final link = detail.helpLink('Help with order #1042')!;
      expect(link.host, 'wa.me');
      expect(link.path, '/201000000000');
      expect(link.queryParameters['text'], 'Help with order #1042');
    });
  });
}
