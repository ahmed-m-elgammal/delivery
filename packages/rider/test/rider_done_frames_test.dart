import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_done_view.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/fake_statement.dart';

/// The Done tab's frames (spec 7): English and Arabic at text scale 1.0 and
/// 1.3, the three header states, the settle line with and without support, the
/// rows of every type including an unknown one, the empty and the error state,
/// a six-digit amount at 1.3, "see older" and the stale banner over data.
///
/// The baselines are committed: goldens/rider_done_*.png, forty frames written
/// on the CI image (ubuntu-latest, Flutter 3.50.2) with
///   flutter test test/rider_done_frames_test.dart --update-goldens \
///     --dart-define=RIDER_EARNINGS_FRAMES=true
/// and then compared clean by a second run on that same image with no update
/// flag, because a baseline written on a different Flutter version or runner
/// does not match pixel-exactly. The file still sits behind its own define:
/// ci.yml passes only RIDER_FRAMES, so the normal gate skips it.
const _frames = bool.fromEnvironment('RIDER_EARNINGS_FRAMES');

/// Forces a reload once, after the first read, so a frame can show
/// what a failed refresh over data looks like.
class _RefreshOnce extends StatefulWidget {
  const _RefreshOnce({required this.statements});

  final RiderStatementRepository statements;

  @override
  State<_RefreshOnce> createState() => _RefreshOnceState();
}

class _RefreshOnceState extends State<_RefreshOnce> {
  int _token = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _token++);
    });
  }

  @override
  Widget build(BuildContext context) =>
      RiderDoneView(statements: widget.statements, reloadToken: _token);
}

void main() {
  setUpAll(loadBrandFonts);

  final locales = {'en': const Locale('en'), 'ar': const Locale('ar')};
  final scales = {'1_0': 1.0, '1_3': 1.3};

  Widget done(RiderStatement s, {VoidCallback? call}) => Scaffold(
    body: RiderDoneView(
      statements: FakeStatement(first: s),
      onCallSupport: call,
    ),
  );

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
      ledgerRow(
        id: 4,
        amount: 6250,
        code: 'MK-4471',
        at: DateTime(2026, 12, 5, 18, 40),
      ),
      ledgerRow(
        id: 3,
        amount: 4800,
        code: 'MK-4468',
        at: DateTime(2026, 12, 5, 17, 15),
      ),
      ledgerRow(
        id: 2,
        kind: RiderLedgerKind.earning,
        amount: -1275,
        at: DateTime(2026, 12, 5, 16, 2),
      ),
      ledgerRow(
        id: 1,
        amount: 9125,
        code: 'MK-4462',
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
        at: DateTime(2026, 12, 5, 16, 55),
      ),
      ledgerRow(
        id: 1,
        amount: 3250,
        code: 'MK-5007',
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
          at: DateTime(2026, 12, 5, 18, 50).subtract(Duration(minutes: 20 * i)),
        ),
    ],
  );

  final cases = <String, Widget Function()>{
    'owe': () => done(owes),
    'owed': () => done(owed),
    'owed_support': () => done(owed, call: () {}),
    // the positive balance with support configured: the only case that
    // draws the hand-in line
    'owe_support': () => done(owes, call: () {}),
    // nothing outstanding, and the two entries that got him there
    'zero': () => done(
      statement(
        collected: 5000,
        handedIn: 5000,
        rows: [
          ledgerRow(
            id: 2,
            kind: RiderLedgerKind.handedIn,
            amount: -5000,
            at: DateTime(2026, 12, 5, 19, 0),
          ),
          ledgerRow(
            id: 1,
            amount: 5000,
            code: 'MK-8001',
            at: DateTime(2026, 12, 5, 17, 0),
          ),
        ],
      ),
    ),
    // every kind, including one the app does not know: it gets no direction
    // and no arrow, because neither is in the data
    'rows': () => done(
      statement(
        balance: 3900,
        collected: 10000,
        earned: 2400,
        handedIn: 5000,
        paidOut: 2000,
        rows: [
          ledgerRow(
            id: 5,
            amount: 10000,
            code: 'MK-1001',
            at: DateTime(2026, 12, 5, 19, 20),
          ),
          ledgerRow(
            id: 4,
            kind: RiderLedgerKind.earning,
            amount: -2400,
            at: DateTime(2026, 12, 5, 18, 15),
          ),
          ledgerRow(
            id: 3,
            kind: RiderLedgerKind.handedIn,
            amount: -5000,
            at: DateTime(2026, 12, 5, 17, 40),
          ),
          ledgerRow(
            id: 2,
            kind: RiderLedgerKind.paidOut,
            amount: 2000,
            at: DateTime(2026, 12, 5, 16, 5),
          ),
          ledgerRow(
            id: 1,
            kind: RiderLedgerKind.other,
            amount: -700,
            at: DateTime(2026, 12, 5, 15, 10),
          ),
        ],
      ),
    ),
    // six digits of piasters: 1,234.56 EGP, and the header has to hold at 1.3
    'big': () => done(
      statement(
        balance: 123456,
        collected: 159456,
        earned: 12600,
        handedIn: 23400,
        rows: [
          ledgerRow(
            id: 4,
            kind: RiderLedgerKind.handedIn,
            amount: -23400,
            at: DateTime(2026, 12, 5, 19, 15),
          ),
          ledgerRow(
            id: 3,
            kind: RiderLedgerKind.earning,
            amount: -12600,
            at: DateTime(2026, 12, 5, 18, 5),
          ),
          ledgerRow(
            id: 2,
            amount: 61000,
            code: 'MK-7315',
            at: DateTime(2026, 12, 5, 17, 25),
          ),
          ledgerRow(
            id: 1,
            amount: 98456,
            code: 'MK-7314',
            at: DateTime(2026, 12, 5, 16, 45),
          ),
        ],
      ),
    ),
    'see_older': () => done(page),
    // data on screen, and the refresh behind it failed: the figure stays and
    // says it may be out of date rather than blanking
    'stale': () => Scaffold(
      body: _RefreshOnce(
        statements: FakeStatement(first: owes, failRefresh: true),
      ),
    ),
    'empty': () => done(statement()),
    'error': () => Scaffold(
      body: RiderDoneView(
        statements: FakeStatement(first: statement(), failFirst: true),
      ),
    ),
  };

  // The one frame on a narrow phone. Every other frame is 390 wide, which is
  // why nobody saw that the row's code-and-date line ran out of width on a 320
  // screen at text scale 1.3 in Arabic and dropped the time off the end: the
  // order code is how a rider names an order when something goes wrong, so the
  // line wraps to two lines instead of truncating.
  testWidgets('done rows ar 320_1_3', (t) async {
    await pumpRider(
      t,
      done(owes),
      locale: const Locale('ar'),
      scale: 1.3,
      width: 320,
      height: 568,
      banner: false,
    );
    await t.pumpAndSettle();
    await expectLater(
      find.byType(RiderDoneView),
      matchesGoldenFile('goldens/rider_done_rows_ar_320_1_3.png'),
    );
    // ignore: avoid_print
    print('\u2705 done rows ar 320_1_3');
  }, skip: !_frames);

  for (final entry in cases.entries) {
    for (final locale in locales.entries) {
      for (final scale in scales.entries) {
        testWidgets('done ${entry.key} ${locale.key} ${scale.key}', (t) async {
          await pumpRider(
            t,
            entry.value(),
            locale: locale.value,
            scale: scale.value,
            banner: false,
          );
          // the stale frame reloads itself after the first read
          await t.pumpAndSettle();
          await expectLater(
            find.byType(RiderDoneView),
            matchesGoldenFile(
              'goldens/rider_done_${entry.key}_${locale.key}_${scale.key}.png',
            ),
          );
          // ci.yml counts these lines and requires one per frame: a group that
          // silently skips (the define not reaching the test process) would
          // otherwise pass as "all tests passed" with nothing rendered.
          // ignore: avoid_print
          print('\u2705 done ${entry.key} ${locale.key} ${scale.key}');
        }, skip: !_frames);
      }
    }
  }
}
