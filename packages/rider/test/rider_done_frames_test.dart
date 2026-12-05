import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_done_view.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/fake_statement.dart';

/// The Done tab's frames (spec 7): English and Arabic at text scale 1.0 and
/// 1.3, the three header states, the settle line with and without support, the
/// rows of every type including an unknown one, the empty and the error state.
///
/// The baselines are not committed yet: this machine has no Flutter toolchain,
/// so the file sits behind its own define until an agent with one runs
///   flutter test test/rider_done_frames_test.dart --update-goldens \
///     --dart-define=RIDER_EARNINGS_FRAMES=true
/// and commits goldens/rider_done_*.png. Until then CI (which passes only
/// RIDER_FRAMES) skips this file rather than failing on missing baselines.
const _frames = bool.fromEnvironment('RIDER_EARNINGS_FRAMES');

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

  final cases = <String, Widget Function()>{
    'owe': () => done(statement(balance: 15000, rows: ledgerRows(4))),
    'owed': () => done(statement(balance: -25000, rows: ledgerRows(4))),
    'owed_support': () => done(
      statement(balance: -25000, rows: ledgerRows(4)),
      call: () {},
    ),
    'zero': () => done(statement()),
    'rows': () => done(
      statement(
        balance: 7600,
        rows: [
          ledgerRow(id: 5, amount: 10000, code: 'MK-1001'),
          ledgerRow(id: 4, kind: RiderLedgerKind.earning, amount: -2400),
          ledgerRow(id: 3, kind: RiderLedgerKind.handedIn, amount: -5000),
          ledgerRow(id: 2, kind: RiderLedgerKind.paidOut, amount: 2000),
          ledgerRow(id: 1, kind: RiderLedgerKind.other, amount: -700),
        ],
      ),
    ),
    'empty': () => done(statement()),
    'error': () => Scaffold(
      body: RiderDoneView(
        statements: FakeStatement(first: statement(), failFirst: true),
      ),
    ),
  };

  for (final entry in cases.entries) {
    for (final locale in locales.entries) {
      for (final scale in scales.entries) {
        testWidgets('done ${entry.key} ${locale.key} ${scale.key}', (
          t,
        ) async {
          await pumpRider(
            t,
            entry.value(),
            locale: locale.value,
            scale: scale.value,
            banner: false,
          );
          await expectLater(
            find.byType(RiderDoneView),
            matchesGoldenFile(
              'goldens/rider_done_${entry.key}_${locale.key}_${scale.key}.png',
            ),
          );
        }, skip: !_frames);
      }
    }
  }
}
