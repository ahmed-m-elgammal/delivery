import 'dart:async';

import 'package:catalog/catalog.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/features/profile/profile_wiring.dart';
import 'package:mobile/features/rider/rider_wiring.dart';
import 'package:mobile/main.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_ledger_tile.dart';
import 'package:rider/src/presentation/rider_profile_screen.dart';
import 'package:test_harness/test_harness.dart';

class _Access implements RiderAccessRepository {
  @override
  Future<RiderAccess> check({bool fresh = false}) async => RiderAccess.approved;
}

class _Orders implements RiderOrdersRepository {
  @override
  Future<RiderOrdersSnapshot> load() async => RiderOrdersSnapshot(
    orders: const [],
    serverTime: DateTime.utc(2026, 12, 6),
  );
}

class _Account implements RiderAccountRepository {
  @override
  Future<RiderProfile> loadProfile() async =>
      const RiderProfile(name: 'QA Rider Ali', phone: '+201000000099');
  @override
  Future<bool?> isOnline() async => false;
  @override
  Future<bool> setOnline({required bool online}) async => online;
  @override
  Future<DateTime> requestDeletion() => throw StateError('not authorized');
  @override
  Future<RiderSupport> loadSupport() async => const RiderSupport();
}

class _Store implements RiderSideStore {
  RiderSide? value;
  @override
  Future<RiderSide?> read(String userId) async => value;
  @override
  Future<void> write(String userId, RiderSide side) async => value = side;
}

/// Scripted data, NOT a backend and NOT real authentication.
class _Ledger implements RiderStatementRepository {
  _Ledger(this.entries, {this.slow = false});
  final List<RiderLedgerRow> entries;
  final bool slow;
  final release = Completer<void>();
  int reads = 0;
  final cursors = <int?>[];
  @override
  Future<RiderStatement> load({int limit = 20, int? before}) async {
    reads++;
    cursors.add(before);
    if (slow) await release.future;
    final all = entries.fold<int>(0, (s, r) => s + r.amountPiasters);
    return RiderStatement(
      balancePiasters: all,
      earnedPiasters: 0,
      collectedPiasters: 0,
      handedInPiasters: 0,
      paidOutPiasters: 0,
      rows: entries
          .where((r) => before == null || r.id < before)
          .take(limit)
          .toList(),
    );
  }
}

List<RiderLedgerRow> _rows(String scenario) {
  final values = switch (scenario) {
    'empty' => <(int, RiderLedgerKind)>[],
    'one_delivery' => [
      (6250, RiderLedgerKind.cashCollected),
      (-1275, RiderLedgerKind.earning),
    ],
    'many' => [
      for (var i = 0; i < 35; i++)
        (1000 + i * 17, RiderLedgerKind.cashCollected),
    ],
    'reverse_settlement' => [
      (18750, RiderLedgerKind.paidOut),
      (-31750, RiderLedgerKind.earning),
      (4780, RiderLedgerKind.cashCollected),
      (3250, RiderLedgerKind.cashCollected),
    ],
    _ => throw StateError(scenario),
  };
  return [
    for (var i = 0; i < values.length; i++)
      RiderLedgerRow(
        id: values.length - i,
        kind: values[i].$2,
        amountPiasters: values[i].$1,
        createdAt: DateTime(2026, 12, 6, 8).subtract(Duration(minutes: i)),
      ),
  ];
}

Future<void> _pump(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(seconds: 1));
}

Future<void> _open(WidgetTester t, String language, _Ledger ledger) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  appLocale.value = Locale(language);
  useRiderAccess(
    _Access(),
    orders: _Orders(),
    account: _Account(),
    statement: ledger,
  );
  final choice = RiderSideChoice(store: _Store(), userId: () => 'qa-rider');
  await choice.load();
  useRiderSide(choice);
  await t.pumpWidget(MarketakApp(theme: brandTestTheme()));
  await t.pump();
  await t.pump(const Duration(seconds: 4));
  await t.pump(const Duration(seconds: 1));
  await t.tap(find.byType(FilledButton).first);
  await _pump(t);
  await _pump(t);
  expect(
    find.byType(HomeScreen),
    findsOneWidget,
    reason: 'fresh fixture sign-in opens customer app',
  );
  // Use localization objects, except numeric expectations, which are independent.
  final context = t.element(find.byType(HomeScreen));
  final catalog = CatalogLocalizations.of(context);
  await t.tap(find.text(catalog.navProfile));
  await _pump(t);
  final rider = RiderLocalizations.of(t.element(find.byType(HomeScreen)));
  await t.ensureVisible(find.text(rider.riderModeLabel));
  await _pump(t);
  await t.tap(find.text(rider.riderModeLabel));
  await _pump(t);
  await _pump(t);
  expect(find.byType(RiderHomeScreen), findsOneWidget);
  t.view.physicalSize = const Size(320, 568);
  await _pump(t);
  await t.tap(find.text(rider.riderDoneTabDone));
  await _pump(t);
  // The bar follows the tab: over the money the title says so, because a bar
  // reading "Orders" above a ledger told a rider nothing about where he was.
  expect(
    find.text(rider.riderDoneTitle),
    findsOneWidget,
    reason: 'the app bar names the money tab it is showing',
  );
  expect(find.text(rider.riderHomeTitle), findsNothing);
}

void main() {
  setUpAll(loadBrandFonts);
  setUp(AppMotion.turnOffForTests);
  tearDown(() {
    useRiderAccess(null);
    riderApproved.value = false;
    appLocale.value = null;
    AppMotion.turnOnForTests();
  });
  for (final lang in ['en', 'ar']) {
    for (final scenario in [
      'empty',
      'one_delivery',
      'many',
      'reverse_settlement',
    ]) {
      testWidgets('app journey $scenario $lang small slow reconciles', (
        t,
      ) async {
        final ledger = _Ledger(_rows(scenario), slow: true);
        await _open(t, lang, ledger);
        expect(
          find.byKey(const Key('rider_done_balance')),
          findsNothing,
          reason: 'slow read must not claim settled zero',
        );
        ledger.release.complete();
        await _pump(t);
        final l10n = RiderLocalizations.of(
          t.element(find.byType(RiderHomeScreen)),
        );
        if (scenario == 'many') {
          await t.dragUntilVisible(
            find.text(l10n.riderDoneOlder),
            find.byType(Scrollable).last,
            const Offset(0, -380),
            maxIteration: 60,
          );
          await t.drag(find.byType(Scrollable).last, const Offset(0, -220));
          await _pump(t);
          await t.tap(find.text(l10n.riderDoneOlder));
          await _pump(t);
          expect(ledger.cursors.whereType<int>(), contains(6));
        }
        final printedRows = <int, int>{};
        Future<void> readVisible() async {
          for (final tile in t.widgetList<RiderLedgerTile>(
            find.byType(RiderLedgerTile),
          )) {
            final texts = t
                .widgetList<Text>(
                  find.descendant(
                    of: find.byWidget(tile),
                    matching: find.byType(Text),
                  ),
                )
                .map((w) => w.data)
                .whereType<String>()
                .toList();
            expect(
              texts,
              contains(switch (tile.row.kind) {
                RiderLedgerKind.cashCollected => l10n.riderDoneRowCollected,
                RiderLedgerKind.earning => l10n.riderDoneRowEarning,
                RiderLedgerKind.handedIn => l10n.riderDoneRowSettlement,
                RiderLedgerKind.paidOut => l10n.riderDoneRowPayout,
                RiderLedgerKind.other => l10n.riderDoneRowOther,
              }),
            );
            // The amount is found by the row's own key, not by position: the
            // tile prints the day and the order code under the figure, so
            // "the last text" was the date, and this assertion read a day
            // number as money.
            final amountFinder = find.descendant(
              of: find.byWidget(tile),
              matching: find.byKey(Key('rider_ledger_amount_${tile.row.id}')),
            );
            expect(
              amountFinder,
              findsOneWidget,
              reason: 'every row prints its own amount once',
            );
            final printed = t.widget<Text>(amountFinder).data!.split(' ').first;
            final amount = (double.parse(printed) * 100).round();
            expect(amount, tile.row.amountPiasters.abs());
            printedRows[tile.row.id] = tile.row.amountPiasters < 0
                ? -amount
                : amount;
          }
        }

        await t.drag(find.byType(Scrollable).last, const Offset(0, 18000));
        await _pump(t);
        for (
          var n = 0;
          n < 70 && printedRows.length < ledger.entries.length;
          n++
        ) {
          await readVisible();
          if (printedRows.length < ledger.entries.length) {
            await t.drag(find.byType(Scrollable).last, const Offset(0, -300));
            await _pump(t);
          }
        }
        expect(
          printedRows.length,
          ledger.entries.length,
          reason: 'every supplied row was read from the rendered app tree',
        );
        final visibleSignedPiasters = printedRows.values.fold<int>(
          0,
          (s, x) => s + x,
        );
        await t.drag(find.byType(Scrollable).last, const Offset(0, 18000));
        await _pump(t);
        final balanceText = t
            .widget<Text>(find.byKey(const Key('rider_done_balance')))
            .data!;
        expect(
          (double.parse(balanceText) * 100).round(),
          visibleSignedPiasters.abs(),
          reason: 'header equals rendered rows',
        );
        expect(
          find.text(
            visibleSignedPiasters > 0
                ? l10n.riderDoneSignOwe
                : visibleSignedPiasters < 0
                ? l10n.riderDoneSignOwed
                : l10n.riderDoneSignZero,
          ),
          findsOneWidget,
        );
        if (scenario == 'reverse_settlement') {
          expect(find.text(l10n.riderDoneRowPayout), findsOneWidget);
          expect(find.text(l10n.riderDoneTagCompanyDown), findsOneWidget);
        }
        // Back to top, then open the actual pushed profile route.
        if (scenario == 'many') {
          await t.drag(find.byType(Scrollable).last, const Offset(0, 12000));
          await _pump(t);
        }
        await t.tap(find.text(l10n.riderAccountEntry));
        await _pump(t);
        expect(find.byType(RiderProfileScreen), findsOneWidget);
        expect(find.text('QA Rider Ali'), findsOneWidget);
        expect(find.text('+201000000099'), findsOneWidget);
        expect(
          t.takeException(),
          isNull,
          reason: '320px layout has no overflow',
        );
        if (scenario == 'one_delivery') {
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/journey_profile_${lang}_320.png'),
          );
        }
        await t.tap(find.byType(BackButton));
        await _pump(t);
        expect(find.byType(RiderProfileScreen), findsNothing);
        expect(find.byKey(const Key('rider_done_balance')), findsOneWidget);
        if (scenario == 'one_delivery') {
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/journey_earnings_${lang}_320.png'),
          );
        }
        await t.tap(find.text(l10n.riderDoneTabNow));
        await _pump(t);
        t.view.physicalSize = const Size(390, 844);
        await _pump(t);
        await t.tap(find.text(l10n.riderShopAsCustomer));
        await _pump(t);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(RiderHomeScreen), findsNothing);
        expect(t.takeException(), isNull);
      });
    }
  }
}
