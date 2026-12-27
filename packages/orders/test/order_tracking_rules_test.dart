import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';

import 'order_tracking_test_support.dart';

void main() {
  final placedAt = DateTime(2025, 12, 3, 20);

  group('cancel rule (rules-v1 6.1, 6.4, 0363)', () {
    test('open while no shop has accepted it', () {
      final detail = trackingDetail([
        partTracking(['placed']),
      ]);
      expect(detail.cancelAvailable, isTrue);
    });

    test('no clock closes it: an unaccepted order stays cancellable', () {
      // 0363: the window is gone. This used to close five minutes after
      // placing; the shop's answer is the only thing that closes it now.
      final detail = trackingDetail([
        partTracking(['placed'], cancellableUntil: placedAt),
      ]);
      expect(detail.cancelAvailable, isTrue);
    });

    test('single vendor: closes at acceptance', () {
      final detail = trackingDetail([
        partTracking(['placed', 'accepted']),
      ]);
      expect(detail.cancelAvailable, isFalse);
    });

    test('multi-vendor: stays open while one vendor has not accepted', () {
      final detail = trackingDetail([
        partTracking(['placed', 'accepted']),
        partTracking(['placed']),
      ]);
      expect(detail.cancelAvailable, isTrue);
    });

    test('multi-vendor: closes once every vendor accepted', () {
      final detail = trackingDetail([
        partTracking(['placed', 'accepted']),
        partTracking(['placed', 'accepted']),
      ]);
      expect(detail.cancelAvailable, isFalse);
    });

    test('a part the server accepted at placement keeps it cancellable', () {
      // An order of items with nothing to prepare is accepted by place_order
      // itself (0119, 0166), with role 'system'. cancel_order counts that as
      // unaccepted on purpose (0120:63-69, 0363), so the app must not close the
      // button on it either.
      final detail = trackingDetail([
        partTracking(['placed', 'accepted'], systemAccept: true),
      ]);
      expect(detail.cancelAvailable, isTrue);
    });

    test('a shop on auto has not answered: the cancel stays open', () {
      // 0363's third arm, and the case the app used to get wrong: a shop on
      // auto_confirm has its part marked ready in the same commit the order
      // lands in (0355), and the server does not count that as the shop taking
      // it until a rider has the bag. Without this the screen hid Cancel on an
      // order the server would have cancelled.
      final part = partTracking(
        ['placed', 'accepted', 'preparing', 'ready'],
        systemAccept: true,
        autoConfirm: true,
      );
      expect(part.hasAccepted, isFalse);
      expect(trackingDetail([part]).cancelAvailable, isTrue);
    });

    test('a flag the read could not resolve is not an answered shop', () {
      // The cautious side of the third arm. A missing flag is not "this shop is
      // off auto": reading it that way hides Cancel on exactly the orders the
      // arm exists for, and hides it silently. Nothing else about this part
      // says answered - no system event, moved past accepted - so without the
      // null arm it would read as the shop having taken it.
      final part = partTracking(
        ['placed', 'accepted', 'preparing', 'ready'],
        autoConfirm: null,
      );
      expect(part.autoConfirm, isNull);
      expect(part.hasAccepted, isFalse);
      expect(trackingDetail([part]).cancelAvailable, isTrue);
    });

    test('the rider taking the bag ends it even on auto', () {
      // the other half of the same arm: once a rider has it, the server counts
      // the part as answered (0363), and the cancel is closed by the pickup
      // rather than by the shop.
      final part = partTracking(
        ['placed', 'accepted', 'preparing', 'ready', 'picked_up'],
        systemAccept: true,
        autoConfirm: true,
      );
      expect(part.hasAccepted, isTrue);
      expect(trackingDetail([part]).cancelAvailable, isFalse);
    });

    test('a scheduled order closes when the shop accepts it', () {
      // The reversal of 0360: for a scheduled order the window used to be the
      // clock, so the shop's own tap did not close the cancel. With no window
      // (0363) that tap is the last moment there is.
      final slot = DateTime(2025, 12, 3, 23);
      final detail = trackingDetail(
        [
          partTracking(['placed', 'accepted']),
        ],
        scheduledFor: slot,
      );
      expect(detail.cancelAvailable, isFalse);
    });

    test('a scheduled order nobody has accepted yet is cancellable', () {
      // What the shop has not seen, it has not taken: the board does not show a
      // scheduled order until release_at (0355), so it stays cancellable until
      // then, and the system's accept at release is not a person either.
      final slot = DateTime(2025, 12, 3, 23);
      final detail = trackingDetail(
        [
          partTracking(['placed'], cancellableUntil: placedAt),
        ],
        scheduledFor: slot,
      );
      expect(detail.cancelAvailable, isTrue);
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
        detail.cancelAvailable,
        isTrue,
      );
    });

    test('multi-vendor: a bag a rider is carrying closes the cancel even while '
        'the other shop has not answered', () {
      // 0242: the server refuses a whole-order cancel with
      // cancel_order:past_pickup once any open bag is picked up or on the way,
      // because a cancel writes no ledger row at all - the rider's fee would
      // never be written and the customer's cash would be off the books. The
      // other shop still being at placed is exactly what would keep this cancel
      // open on the acceptance rule alone, so the check is on the bag.
      final detail = trackingDetail([
        partTracking(['placed', 'accepted', 'picked_up', 'on_the_way']),
        partTracking(['placed']),
      ]);
      expect(
        detail.cancelAvailable,
        isFalse,
      );
    });

    test('multi-vendor: a bag on the counter with a rider on it keeps the '
        'cancel open', () {
      // The guard is the pickup line, not the assignment: at ready no money has
      // been written and the rider can hand the bag back himself (0155), so a
      // cancel costs him nothing and the customer keeps their cancel.
      final detail = trackingDetail([
        partTracking(['placed', 'accepted', 'preparing', 'ready']),
        partTracking(['placed']),
      ]);
      expect(
        detail.cancelAvailable,
        isTrue,
      );
    });

    test('a system-accepted part a rider has picked up closes the cancel', () {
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
        trackingDetail([part]).cancelAvailable,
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
        trackingDetail([part]).cancelAvailable,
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
        trackingDetail([part]).cancelAvailable,
        isTrue,
      );
    });

    test('a part the vendor moved on from accepted closes the cancel', () {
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
      // a part with no events is placed, not accepted: nothing has taken the
      // order, so the cancel is open. This line asserted the opposite while a
      // missing deadline meant a closed window (0363 retires that reading).
      expect(trackingDetail([part]).cancelAvailable, isTrue);
    });
  });
}
