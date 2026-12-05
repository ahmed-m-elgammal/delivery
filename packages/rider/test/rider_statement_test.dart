import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';

/// The statement is read, never recomputed. These cases pin the reading: the
/// server's own figures, the sign that splits a settlement into two different
/// events, and the neutral row an unknown entry type gets.
void main() {
  Map<String, Object?> payload({
    int balance = 0,
    int earned = 0,
    int collected = 0,
    int handedIn = 0,
    int paidOut = 0,
    List<Map<String, Object?>> rows = const [],
  }) => {
    'is_online': true,
    'balance': balance,
    'earned': earned,
    'collected': collected,
    'handed_in': handedIn,
    'paid_out': paidOut,
    'rows': rows,
  };

  Map<String, Object?> entry(
    String type,
    int amount, {
    int id = 1,
    String? code,
    String? at,
  }) => {
    'id': id,
    'entry_type': type,
    'amount': amount,
    'note': null,
    'created_at': at ?? '2026-12-05T18:30:00+00:00',
    'order_code': code,
  };

  test('every figure is the server\'s own number', () {
    final s = RiderStatement.fromJson(
      payload(
        balance: 15000,
        earned: 2400,
        collected: 10000,
        handedIn: 5000,
        paidOut: 2000,
      ),
    );
    expect(s.balancePiasters, 15000);
    expect(s.earnedPiasters, 2400);
    expect(s.collectedPiasters, 10000);
    expect(s.handedInPiasters, 5000);
    expect(s.paidOutPiasters, 2000);
  });

  test('a balance that disagrees with the parts stays the balance', () {
    // collected 10000 - earned 2400 - handed_in 0 + paid_out 0 = 7600, and the
    // server says 8100. The screen must print 8100: an entry type outside the
    // three that make up the identity has moved the account, and a screen that
    // derived the figure would print 7600 and call it the rider's money.
    final s = RiderStatement.fromJson(
      payload(balance: 8100, earned: 2400, collected: 10000),
    );
    expect(s.balancePiasters, 8100);
    expect(s.balancePiasters, isNot(10000 - 2400));
  });

  test('a settlement splits on its sign, never on its type alone', () {
    final s = RiderStatement.fromJson(
      payload(
        rows: [
          entry('settlement', -5000, id: 3),
          entry('settlement', 2000, id: 2),
          entry('cash_collected', 10000, id: 1),
        ],
      ),
    );
    expect(s.rows[0].kind, RiderLedgerKind.handedIn);
    expect(s.rows[1].kind, RiderLedgerKind.paidOut);
    expect(s.rows[2].kind, RiderLedgerKind.cashCollected);
  });

  test('an unknown entry type is its own neutral row', () {
    for (final type in ['adjustment', 'refusal_correction', 'something_new']) {
      final s = RiderStatement.fromJson(
        payload(rows: [entry(type, -700)]),
      );
      expect(s.rows.single.kind, RiderLedgerKind.other, reason: type);
    }
  });

  test('the row keeps its order code, its instant and its cursor id', () {
    final s = RiderStatement.fromJson(
      payload(
        rows: [
          entry(
            'rider_earning',
            -2400,
            id: 42,
            code: 'MK-1001',
            at: '2026-12-05T18:30:00+00:00',
          ),
        ],
      ),
    );
    final row = s.rows.single;
    expect(row.id, 42);
    expect(row.orderCode, 'MK-1001');
    expect(row.amountPiasters, -2400);
    expect(row.createdAt, isNotNull);
    expect(row.createdAt!.isUtc, isFalse, reason: 'an instant is read on the phone clock');
  });

  test('a row without an order or a time keeps nulls, not zeros', () {
    final s = RiderStatement.fromJson(
      payload(rows: [
        {'id': 7, 'entry_type': 'cash_collected', 'amount': 500},
      ]),
    );
    final row = s.rows.single;
    expect(row.orderCode, isNull);
    expect(row.createdAt, isNull);
    expect(row.amountPiasters, 500);
  });

  test('an empty statement is zeros and no rows', () {
    final s = RiderStatement.fromJson(payload());
    expect(s.balancePiasters, 0);
    expect(s.rows, isEmpty);
  });
}
