import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';

import 'order_tracking_test_support.dart';

void main() {
  final placedAt = DateTime(2025, 12, 3, 20);

  group('cancel rule (rules-v1 6.1, 6.4)', () {
    test('open inside the window while the vendor has not accepted', () {
      final detail = trackingDetail([
        partTracking(['placed']),
      ]);
      expect(
        detail.cancelAvailable(placedAt.add(const Duration(minutes: 4))),
        isTrue,
      );
    });

    test('closes when the 5 minute window ends', () {
      final detail = trackingDetail([
        partTracking(['placed']),
      ]);
      expect(
        detail.cancelAvailable(placedAt.add(const Duration(minutes: 5))),
        isFalse,
      );
    });

    test('single vendor: closes at acceptance, inside the window', () {
      final detail = trackingDetail([
        partTracking(['placed', 'accepted']),
      ]);
      expect(
        detail.cancelAvailable(placedAt.add(const Duration(minutes: 2))),
        isFalse,
      );
    });

    test('multi-vendor: stays open while one vendor has not accepted', () {
      final detail = trackingDetail([
        partTracking(['placed', 'accepted']),
        partTracking(['placed']),
      ]);
      expect(
        detail.cancelAvailable(placedAt.add(const Duration(minutes: 2))),
        isTrue,
      );
    });

    test('multi-vendor: closes once every vendor accepted', () {
      final detail = trackingDetail([
        partTracking(['placed', 'accepted']),
        partTracking(['placed', 'accepted']),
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
      final detail = trackingDetail([
        partTracking(['placed', 'accepted'], systemAccept: true),
      ]);
      expect(
        detail.cancelAvailable(placedAt.add(const Duration(minutes: 2))),
        isTrue,
      );
    });

    test('a scheduled order stays cancellable after the shop accepts it, '
        'until its own window', () {
      // 0360: cancel_order no longer refuses a scheduled order the moment every
      // part is accepted. The mom accepts a 7pm order at 11am because her board
      // invites her to, and that tap must not take the free cancel the server
      // promised until an hour before the slot. The app reads the server's own
      // cancellable_until, so the two sides cannot disagree.
      final slot = DateTime(2025, 12, 3, 23);
      final until = slot.subtract(const Duration(hours: 1));
      final detail = trackingDetail(
        [
          partTracking(
            ['placed', 'accepted'],
            cancellableUntil: until,
          ),
        ],
        scheduledFor: slot,
      );
      expect(detail.cancelDeadline, until);
      expect(
        detail.cancelAvailable(placedAt.add(const Duration(minutes: 2))),
        isTrue,
      );
      expect(detail.cancelAvailable(until.add(const Duration(minutes: 1))),
          isFalse);
    });

    test('an order for now still closes at acceptance', () {
      final detail = trackingDetail([
        partTracking(['placed', 'accepted']),
      ]);
      expect(
        detail.cancelAvailable(placedAt.add(const Duration(minutes: 2))),
        isFalse,
      );
    });

    test('a server acceptance is not the vendor taking the order, but the '
        'order still reads as accepted', () {
      final part = partTracking(['placed', 'accepted'], systemAccept: true);
      expect(part.hasAccepted, isFalse);
      // the screen still shows where the order actually is
      expect(part.currentStep.code, 'accepted');
      expect(part.isStopped, isFalse);
    });

    test('multi-vendor: a system acceptance on one part does not close it '
        'while the other is still waiting', () {
      final detail = trackingDetail([
        partTracking(['placed', 'accepted'], systemAccept: true),
        partTracking(['placed']),
      ]);
      expect(
        detail.cancelAvailable(placedAt.add(const Duration(minutes: 2))),
        isTrue,
      );
    });

    test('multi-vendor: a bag a rider is carrying closes the window even while '
        'the other shop has not answered', () {
      // 0242: the server refuses a whole-order cancel with
      // cancel_order:past_pickup once any open bag is picked up or on the way,
      // because a cancel writes no ledger row at all - the rider's fee would
      // never be written and the customer's cash would be off the books. The
      // other shop still being at placed is exactly what used to keep this
      // window open, so the check is on the bag, not on the acceptances.
      final detail = trackingDetail([
        partTracking(['placed', 'accepted', 'picked_up', 'on_the_way']),
        partTracking(['placed']),
      ]);
      expect(
        detail.cancelAvailable(placedAt.add(const Duration(minutes: 2))),
        isFalse,
      );
    });

    test('multi-vendor: a bag on the counter with a rider on it keeps the '
        'window open', () {
      // The guard is the pickup line, not the assignment: at ready no money has
      // been written and the rider can hand the bag back himself (0155), so a
      // cancel costs him nothing and the customer keeps their window.
      final detail = trackingDetail([
        partTracking(['placed', 'accepted', 'preparing', 'ready']),
        partTracking(['placed']),
      ]);
      expect(
        detail.cancelAvailable(placedAt.add(const Duration(minutes: 2))),
        isTrue,
      );
    });

    test('a system-accepted part a rider has picked up closes the window', () {
      // The server's rule is both halves (0120:63-69): unaccepted only while
      // accepted_at is null OR the part is still at 'accepted' on a system
      // event. A no-prep part the rider picked up has accepted_at set and sits
      // at picked_up, so cancel_order refuses with vendor_accepted. Reading only
      // "no system event" offered Cancel and then failed on the customer.
      final part = partTracking(
        ['placed', 'accepted', 'picked_up'],
        systemAccept: true,
      );
      expect(part.hasAccepted, isTrue);
      expect(
        trackingDetail([part]).cancelAvailable(
          placedAt.add(const Duration(minutes: 2)),
        ),
        isFalse,
      );
    });

    test('the rule reads accepted_at, so a part the server accepted counts '
        'even when no accepted event is in the read', () {
      // 0120 starts from the column: accepted_at is null OR still sitting at
      // accepted on a system event. A read that drops events must not reopen a
      // window the server has closed.
      final part = partTracking(
        ['placed'],
        acceptedAt: placedAt.add(const Duration(minutes: 1)),
      );
      expect(part.hasAccepted, isTrue);
      expect(
        trackingDetail([part]).cancelAvailable(
          placedAt.add(const Duration(minutes: 2)),
        ),
        isFalse,
      );
    });

    test('an accepted event with no accepted_at is not an acceptance', () {
      // The other half of the same rule: the column is the fact. Inferring
      // acceptance from the event list is what let the app drift from the
      // server's rule in the first place.
      final part = partTracking(['placed', 'accepted'], acceptedAt: null);
      expect(part.hasAccepted, isFalse);
      expect(
        trackingDetail([part]).cancelAvailable(
          placedAt.add(const Duration(minutes: 2)),
        ),
        isTrue,
      );
    });

    test('a part the vendor moved on from accepted closes the window', () {
      final part = partTracking(['placed', 'accepted', 'ready'], systemAccept: true);
      expect(part.hasAccepted, isTrue);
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
      final part = partTracking(['placed', 'packing'], flow: flow);
      expect(part.currentStep.code, 'packing');
      expect(part.timeline.map((s) => s.code), [
        'placed',
        'packing',
        'collected',
      ]);
    });

    test('a cancelled part ends its timeline on the cancel step', () {
      final part = partTracking(['placed', 'accepted', 'cancelled']);
      expect(part.isStopped, isTrue);
      expect(part.timeline.map((s) => s.code), [
        'placed',
        'accepted',
        'cancelled',
      ]);
    });

    test('a rejected part ends its timeline on the reject step', () {
      final part = partTracking(['placed', 'rejected']);
      expect(part.currentStep.kind, OrderStepKind.reject);
      expect(part.timeline.last.code, 'rejected');
    });

    test('the headline is the bag still moving, the least advanced one', () {
      // 0217: the headline says what is happening now and must never go
      // backwards, so the bag furthest behind among those still moving leads;
      // a stopped part never does.
      final detail = trackingDetail([
        partTracking(['placed', 'accepted', 'preparing', 'ready']),
        partTracking(['placed', 'accepted']),
        partTracking(['placed', 'rejected']),
      ]);
      expect(detail.headlinePart.currentStep.code, 'accepted');
    });

    test('allStopped only when every part is cancelled or rejected', () {
      expect(
        trackingDetail([
          partTracking(['placed', 'cancelled']),
        ]).allStopped,
        isTrue,
      );
      expect(
        trackingDetail([
          partTracking(['placed', 'rejected']),
          partTracking(['placed']),
        ]).allStopped,
        isFalse,
      );
    });

    test('empty events fall back to the flow first step, no throw', () {
      final part = partTracking([]);
      expect(part.currentStep.code, 'placed');
      expect(trackingDetail([part]).headlinePart, same(part));
      expect(trackingDetail([part]).cancelAvailable(placedAt), isFalse);
    });
  });
}
