import 'package:rider/rider.dart';

import 'fake_statement.dart';

/// The day the Done frames show: one rider's real afternoon, as the server
/// would send it. Every balance below is exactly what its rows add up to, and
/// the amounts are a rider's day rather than round numbers, because Ali reads
/// the header and the rows together and a header that is not the sum of the
/// rows under it reads as a bug in the screen even when the server is right.
///
/// The three per-order figures ride on every row of an order (0147): what he
/// collected on it, what he earned on it, and what it leaves him owing.

// ---- the day the frames show -------------------------------------------
// Every balance below is exactly what its rows add up to, and the amounts are
// a rider's real day rather than round numbers: Ali reads the header and the
// rows together, and a header that is not the sum of the rows under it reads
// as a bug in the screen even when the server is the one that is right.

/// 62.50 + 48.00 + 91.25 collected, 12.75 credited, 100.00 handed in:
/// 89.00 EGP owed to the company, with the hand-in direction on screen.
final owes = statement(
  balance: 8900,
  collected: 20175,
  earned: 1275,
  handedIn: 10000,
  rows: [
    ledgerRow(
      id: 5,
      kind: RiderLedgerKind.handedIn,
      amount: -10000,
      at: DateTime(2026, 12, 5, 19, 5),
    ),
    // an order carries three figures on every one of its rows (0147): what
    // he collected on it, what he earned on it, and what it leaves him owing
    ledgerRow(
      id: 4,
      amount: 6250,
      code: 'MK-4471',
      collected: 6250,
      earned: 0,
      net: 6250,
      at: DateTime(2026, 12, 5, 18, 40),
    ),
    ledgerRow(
      id: 3,
      amount: 4800,
      code: 'MK-4468',
      collected: 4800,
      earned: 0,
      net: 4800,
      at: DateTime(2026, 12, 5, 17, 15),
    ),
    ledgerRow(
      id: 2,
      kind: RiderLedgerKind.earning,
      amount: -1275,
      code: 'MK-4462',
      collected: 9125,
      earned: 1275,
      net: 7850,
      at: DateTime(2026, 12, 5, 16, 2),
    ),
    ledgerRow(
      id: 1,
      amount: 9125,
      code: 'MK-4462',
      collected: 9125,
      earned: 1275,
      net: 7850,
      at: DateTime(2026, 12, 5, 15, 30),
    ),
  ],
);

/// 32.50 + 47.80 collected, 317.50 credited, 187.50 paid out:
/// 49.70 EGP the company owes him, with the payout on screen.
final owed = statement(
  balance: -4970,
  collected: 8030,
  earned: 31750,
  paidOut: 18750,
  rows: [
    ledgerRow(
      id: 4,
      kind: RiderLedgerKind.paidOut,
      amount: 18750,
      at: DateTime(2026, 12, 5, 18, 20),
    ),
    ledgerRow(
      id: 3,
      kind: RiderLedgerKind.earning,
      amount: -31750,
      at: DateTime(2026, 12, 5, 17, 45),
    ),
    ledgerRow(
      id: 2,
      amount: 4780,
      code: 'MK-5003',
      collected: 4780,
      earned: 0,
      net: 4780,
      at: DateTime(2026, 12, 5, 16, 55),
    ),
    ledgerRow(
      id: 1,
      amount: 3250,
      code: 'MK-5007',
      collected: 3250,
      earned: 0,
      net: 3250,
      at: DateTime(2026, 12, 5, 16, 10),
    ),
  ],
);

/// One page of thirty, so "see older" is on screen: twenty-eight
/// collections (520.00), one credit (127.50) and one hand-in (100.00).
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

