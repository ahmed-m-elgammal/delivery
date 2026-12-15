import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_done_view.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/done_day.dart';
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

  // The day the frames' fixtures were written on, pinned as the clock: the
  // "today" figure is read from the phone's calendar, and a frame rendered on
  // another day would show a rider who earned nothing today beside a ledger of
  // the afternoon he did.
  DateTime clock() => DateTime(2026, 12, 5, 21);

  Widget done(RiderStatement s, {VoidCallback? call}) => Scaffold(
    body: RiderDoneView(
      statements: FakeStatement(first: s),
      onCallSupport: call,
      clock: clock,
    ),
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
            collected: 5000,
            earned: 0,
            net: 5000,
            at: DateTime(2026, 12, 5, 17, 0),
            endedAt: DateTime(2026, 12, 5, 17, 0),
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
            collected: 10000,
            earned: 2400,
            net: 7600,
            at: DateTime(2026, 12, 5, 19, 20),
            endedAt: DateTime(2026, 12, 5, 19, 20),
          ),
          ledgerRow(
            id: 4,
            kind: RiderLedgerKind.earning,
            amount: -2400,
            code: 'MK-1001',
            collected: 10000,
            earned: 2400,
            net: 7600,
            at: DateTime(2026, 12, 5, 18, 15),
            endedAt: DateTime(2026, 12, 5, 18, 15),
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
            collected: 61000,
            earned: 0,
            net: 61000,
            at: DateTime(2026, 12, 5, 17, 25),
            endedAt: DateTime(2026, 12, 5, 17, 25),
          ),
          ledgerRow(
            id: 1,
            amount: 98456,
            code: 'MK-7314',
            collected: 98456,
            earned: 0,
            net: 98456,
            at: DateTime(2026, 12, 5, 16, 45),
            endedAt: DateTime(2026, 12, 5, 16, 45),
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
    frameRan('done rows ar 320_1_3');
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
          frameRan('done ${entry.key} ${locale.key} ${scale.key}');
        }, skip: !_frames);
      }
    }
  }
}
