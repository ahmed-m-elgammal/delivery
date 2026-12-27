part of 'supabase_orders_read_test.dart';

// The cancel rule as the read sees it: what the wire shape has to carry for the
// app to answer the way the server does (0363). Kept beside the other read
// tests, in a file that says what it covers.

void cancelReadTests() {
  test('the read carries who wrote an event, so a server acceptance does not '
      'close the cancel window', () {
    final detail = OrdersMapper.tracking(
      _order(
        id: 'e0000000-0000-4000-8000-000000000009',
        parts: [
          _part(
            // a known non-auto shop, so this test proves the system-acceptance
            // arm rather than passing on the unknown one
            autoConfirm: false,
            // place_order wrote accepted_at for the part it accepted itself
            acceptedAt: '2026-12-04T09:00:01Z',
            events: const [
              {
                'status_code': 'placed',
                'part_id': 'p1',
                'at': '2026-12-04T09:00:00Z',
                'actor_role': 'system',
              },
              {
                'status_code': 'accepted',
                'part_id': 'p1',
                'at': '2026-12-04T09:00:01Z',
                'actor_role': 'system',
              },
            ],
          ),
        ],
        events: const [
          {
            'status_code': 'placed',
            'part_id': 'p1',
            'at': '2026-12-04T09:00:00Z',
            'actor_role': 'system',
          },
          {
            'status_code': 'accepted',
            'part_id': 'p1',
            'at': '2026-12-04T09:00:01Z',
            'actor_role': 'system',
          },
        ],
      ),
      _steps,
      cancelWindowMin: 5,
    );
    final part = detail.parts.single;
    expect(part.events.last.actorRole, 'system');
    expect(part.hasAccepted, isFalse,
        reason: 'place_order accepted this part, the vendor did not (0119)');
    // a system acceptance is not the shop taking it, so the server would cancel
    // this order (0120, 0363) and the screen has to offer it
    expect(detail.cancelAvailable, isTrue);
  });

  test('the read carries the shop\'s auto_confirm flag, which the cancel rule '
      'needs', () {
    // 0363 counts a part from an auto_confirm shop as unaccepted until a rider
    // has it, and the app can only mirror that if the read carries the flag.
    final detail = OrdersMapper.tracking(
      _order(
        id: 'e0000000-0000-4000-8000-00000000000a',
        parts: [
          _part(
            status: 'preparing',
            acceptedAt: '2026-12-04T09:00:01Z',
            autoConfirm: true,
            events: const [
              {
                'status_code': 'placed',
                'part_id': 'p1',
                'at': '2026-12-04T09:00:00Z',
                'actor_role': 'system',
              },
              {
                'status_code': 'accepted',
                'part_id': 'p1',
                'at': '2026-12-04T09:00:01Z',
                'actor_role': 'system',
              },
              {
                'status_code': 'preparing',
                'part_id': 'p1',
                'at': '2026-12-04T09:00:02Z',
                'actor_role': 'system',
              },
            ],
          ),
        ],
      ),
      _steps,
      cancelWindowMin: 5,
    );
    final part = detail.parts.single;
    expect(part.autoConfirm, isTrue);
    expect(part.hasAccepted, isFalse,
        reason: 'the shop\'s board took it, not the shop (0355, 0363)');
    expect(detail.cancelAvailable, isTrue);
  });

  test('an embed that did not resolve leaves the flag unknown, not off', () {
    // The read the app must survive: the vendor row comes back without
    // auto_confirm - a schema cache that predates the column, a vendor this
    // user cannot see. Unknown is not false: false would say the shop answered
    // and hide Cancel, which is the bug this whole arm exists to fix.
    final detail = OrdersMapper.tracking(
      _order(
        id: 'e0000000-0000-4000-8000-00000000000b',
        parts: [
          _part(
            status: 'preparing',
            acceptedAt: '2026-12-04T09:00:01Z',
            events: const [
              {
                'status_code': 'placed',
                'part_id': 'p1',
                'at': '2026-12-04T09:00:00Z',
                'actor_role': 'system',
              },
              {
                'status_code': 'accepted',
                'part_id': 'p1',
                'at': '2026-12-04T09:00:01Z',
                'actor_role': 'system',
              },
            ],
          ),
        ],
      ),
      _steps,
      cancelWindowMin: 5,
    );
    final part = detail.parts.single;
    expect(part.autoConfirm, isNull);
    expect(part.hasAccepted, isFalse);
    expect(detail.cancelAvailable, isTrue);
  });
}
