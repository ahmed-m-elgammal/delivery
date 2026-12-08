import 'package:rider/rider.dart';

import 'fake_statement.dart';

/// The day the Done frames show: one rider's real afternoon, as the server
/// would send it. Every balance below is exactly what its rows add up to, and
/// the amounts are a rider's day rather than round numbers, because Ali reads
/// the header and the rows together and a header that is not the sum of the
/// rows under it reads as a bug in the screen even when the server is right.
///
/// Every order here earned something. An order that reads collected 62.50,
/// earned 0, owes 62.50 says the rider delivered it for nothing, and no day
/// looks like that: 0105 writes the earning on the part delivered first, so a
/// delivered order has an earning row unless the fee was zero. A fixture that
/// prints a zero earning teaches a reader to distrust the column.
///
/// The three per-order figures and the end time ride on every row of an order
/// (0147): what he collected on it, what he earned on it, what it leaves him
/// owing, and when he finished it - the last bag's delivery, which is the
/// instant the history tab prints for the same order.

/// 62.50 + 48.00 + 91.25 collected, 12.50 + 10.00 + 12.75 earned, 100.00 handed
/// in: 66.50 EGP owed to the company, with the hand-in direction on screen.
final owes = statement(
  balance: 6650,
  collected: 20175,
  earned: 3525,
  handedIn: 10000,
  rows: [
    ledgerRow(
      id: 7,
      kind: RiderLedgerKind.handedIn,
      amount: -10000,
      at: DateTime(2026, 12, 5, 19, 5),
    ),
    // an order carries its three figures and its end time on every one of its
    // rows, and its earning lands a minute after the delivery
    ledgerRow(
      id: 6,
      kind: RiderLedgerKind.earning,
      amount: -1250,
      code: 'MK-4471',
      orderId: '00000000-0000-4000-8000-000000004471',
      collected: 6250,
      earned: 1250,
      net: 5000,
      at: DateTime(2026, 12, 5, 18, 41),
      endedAt: DateTime(2026, 12, 5, 18, 40),
    ),
    ledgerRow(
      id: 5,
      amount: 6250,
      code: 'MK-4471',
      orderId: '00000000-0000-4000-8000-000000004471',
      collected: 6250,
      earned: 1250,
      net: 5000,
      at: DateTime(2026, 12, 5, 18, 40),
      endedAt: DateTime(2026, 12, 5, 18, 40),
    ),
    ledgerRow(
      id: 4,
      kind: RiderLedgerKind.earning,
      amount: -1000,
      code: 'MK-4468',
      orderId: '00000000-0000-4000-8000-000000004468',
      collected: 4800,
      earned: 1000,
      net: 3800,
      at: DateTime(2026, 12, 5, 17, 16),
      endedAt: DateTime(2026, 12, 5, 17, 15),
    ),
    ledgerRow(
      id: 3,
      amount: 4800,
      code: 'MK-4468',
      orderId: '00000000-0000-4000-8000-000000004468',
      collected: 4800,
      earned: 1000,
      net: 3800,
      at: DateTime(2026, 12, 5, 17, 15),
      endedAt: DateTime(2026, 12, 5, 17, 15),
    ),
    ledgerRow(
      id: 2,
      kind: RiderLedgerKind.earning,
      amount: -1275,
      code: 'MK-4462',
      orderId: '00000000-0000-4000-8000-000000004462',
      collected: 9125,
      earned: 1275,
      net: 7850,
      at: DateTime(2026, 12, 5, 16, 2),
      endedAt: DateTime(2026, 12, 5, 15, 30),
    ),
    ledgerRow(
      id: 1,
      amount: 9125,
      code: 'MK-4462',
      orderId: '00000000-0000-4000-8000-000000004462',
      collected: 9125,
      earned: 1275,
      net: 7850,
      at: DateTime(2026, 12, 5, 15, 30),
      endedAt: DateTime(2026, 12, 5, 15, 30),
    ),
  ],
);

/// 32.50 + 47.80 collected, 317.50 + 9.50 + 6.50 earned, 187.50 paid out:
/// 65.70 EGP the company owes him, with the payout on screen.
final owed = statement(
  balance: -6570,
  collected: 8030,
  earned: 33350,
  paidOut: 18750,
  rows: [
    ledgerRow(
      id: 6,
      kind: RiderLedgerKind.paidOut,
      amount: 18750,
      at: DateTime(2026, 12, 5, 18, 20),
    ),
    ledgerRow(
      id: 5,
      kind: RiderLedgerKind.earning,
      amount: -31750,
      at: DateTime(2026, 12, 5, 17, 45),
    ),
    ledgerRow(
      id: 4,
      kind: RiderLedgerKind.earning,
      amount: -950,
      code: 'MK-5003',
      orderId: '00000000-0000-4000-8000-000000005003',
      collected: 4780,
      earned: 950,
      net: 3830,
      at: DateTime(2026, 12, 5, 16, 56),
      endedAt: DateTime(2026, 12, 5, 16, 55),
    ),
    ledgerRow(
      id: 3,
      amount: 4780,
      code: 'MK-5003',
      orderId: '00000000-0000-4000-8000-000000005003',
      collected: 4780,
      earned: 950,
      net: 3830,
      at: DateTime(2026, 12, 5, 16, 55),
      endedAt: DateTime(2026, 12, 5, 16, 55),
    ),
    ledgerRow(
      id: 2,
      kind: RiderLedgerKind.earning,
      amount: -650,
      code: 'MK-5007',
      orderId: '00000000-0000-4000-8000-000000005007',
      collected: 3250,
      earned: 650,
      net: 2600,
      at: DateTime(2026, 12, 5, 16, 11),
      endedAt: DateTime(2026, 12, 5, 16, 10),
    ),
    ledgerRow(
      id: 1,
      amount: 3250,
      code: 'MK-5007',
      orderId: '00000000-0000-4000-8000-000000005007',
      collected: 3250,
      earned: 650,
      net: 2600,
      at: DateTime(2026, 12, 5, 16, 10),
      endedAt: DateTime(2026, 12, 5, 16, 10),
    ),
  ],
);

/// One page of thirty, so "see older" is on screen: twenty-eight
/// collections (520.00), one credit (127.50) and one hand-in (100.00).
///
/// The collections carry no earning here, which is what a paged fixture needs
/// and not what a day looks like: this one is only ever read for the cursor and
/// the footer, never as a frame a person judges the money by.
final page = statement(
  balance: 29250,
  collected: 52000,
  earned: 12750,
  handedIn: 10000,
  rows: [
    ledgerRow(
      id: 30,
      kind: RiderLedgerKind.handedIn,
      amount: -10000,
      at: DateTime(2026, 12, 5, 19, 30),
    ),
    ledgerRow(
      id: 29,
      kind: RiderLedgerKind.earning,
      amount: -12750,
      at: DateTime(2026, 12, 5, 19, 10),
    ),
    for (var i = 0; i < 28; i++)
      ledgerRow(
        id: 28 - i,
        amount: const [1750, 2250, 1500, 2000, 2500, 1250, 1750][i % 7],
        code: 'MK-${4400 + i}',
        collected: const [1750, 2250, 1500, 2000, 2500, 1250, 1750][i % 7],
        earned: 0,
        net: const [1750, 2250, 1500, 2000, 2500, 1250, 1750][i % 7],
        at: DateTime(2026, 12, 5, 18, 50).subtract(Duration(minutes: 20 * i)),
      ),
  ],
);
