import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

/// The timeline draws steps in flow order and puts each step's own time beside
/// it, so the times must read downwards: never a step reached before the one
/// above it, whatever order the event rows arrived in.
void main() {
  OrderPartTracking partWith(List<OrderStepEvent> events) => OrderPartTracking(
    vendorNameEn: 'Abu Tarek',
    vendorNameAr: 'أبو طارق',
    itemCount: 2,
    totalPiasters: 9500,
    flow: const [
      OrderStatusStep(code: 'placed', position: 10, textKey: 'status.placed'),
      OrderStatusStep(
        code: 'accepted',
        position: 20,
        textKey: 'status.accepted',
      ),
      OrderStatusStep(
        code: 'preparing',
        position: 30,
        textKey: 'status.preparing',
      ),
    ],
    events: events,
  );

  test('the shipped tracking detail draws its times in order', () {
    for (final part in wireframeTracking().parts) {
      final times = [
        for (final step in part.timeline) part.reachedAt(step.code),
      ].whereType<DateTime>().toList();
      expect(times, isNotEmpty);
      for (var i = 1; i < times.length; i++) {
        expect(
          times[i].isBefore(times[i - 1]),
          isFalse,
          reason: 'the timeline must not show a step reached before the one above it',
        );
      }
    }
  });

  test(
    'the steps keep their flow order whatever order the rows arrived in',
    () {
      final part = partWith([
        OrderStepEvent(code: 'placed', at: DateTime(2026, 12, 4, 14, 8)),
        OrderStepEvent(code: 'accepted', at: DateTime(2026, 12, 4, 14, 4)),
      ]);

      expect(part.timeline.map((s) => s.code), [
        'placed',
        'accepted',
        'preparing',
      ]);
    },
  );

  test('the current step is the last one that happened, not the last row', () {
    final part = partWith([
      OrderStepEvent(code: 'preparing', at: DateTime(2026, 12, 4, 14, 6)),
      OrderStepEvent(code: 'accepted', at: DateTime(2026, 12, 4, 14, 4)),
    ]);

    expect(part.currentStep.code, 'preparing');
  });
}
