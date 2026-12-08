import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_history_view.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/fake_history.dart';

/// The History tab: the deliveries a rider has finished, as records.
///
/// What it must never do is print money. The money tab answers what a delivery
/// was worth, from the ledger; a figure here would be a second, different sum
/// of the same history, and a rider reading two numbers would not know which
/// one he is owed.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> pump(
    WidgetTester t,
    RiderHistoryRepository history, {
    Locale locale = const Locale('en'),
  }) => pumpRider(
    t,
    Scaffold(body: RiderHistoryView(history: history)),
    locale: locale,
  );

  RiderLocalizations l10n(WidgetTester t) => l10nOf(t, RiderHistoryView);

  testWidgets('a finished delivery is its code, its end and how it ended', (
    t,
  ) async {
    await pump(
      t,
      FakeHistory(
        first: page([
          entry(id: 9, code: 'MK-4471', at: DateTime(2026, 12, 5, 18, 40)),
          entry(
            id: 8,
            code: 'MK-4468',
            status: 'cancelled',
            at: DateTime(2026, 12, 5, 17, 15),
          ),
        ]),
      ),
    );
    final words = l10n(t);
    expect(find.textContaining('MK-4471'), findsOneWidget);
    expect(find.textContaining('MK-4468'), findsOneWidget);
    expect(find.text(words.riderStatusDelivered), findsOneWidget);
    expect(find.text(words.riderStatusCancelled), findsOneWidget);
    // the day it ended, on the line under the code
    expect(find.textContaining('5 Dec'), findsNWidgets(2));
  });

  testWidgets('the list carries no amount of any kind', (t) async {
    await pump(t, FakeHistory(first: page(entries(3))));
    final money = RegExp(r'^[0-9]+(\.[0-9]+)?$');
    final figures = [
      for (final w in t.widgetList<Text>(find.byType(Text)))
        if (w.data != null && money.hasMatch(w.data!.trim())) w.data,
    ];
    expect(figures, isEmpty, reason: 'history is what happened, not what it paid');
  });

  testWidgets('an empty history says so and still shows the tab', (t) async {
    await pump(t, FakeHistory(first: page([])));
    expect(find.text(l10n(t).riderHistoryEmpty), findsOneWidget);
  });

  testWidgets('a failed first read is an error with a retry', (t) async {
    await pump(t, FakeHistory(first: page([]), failFirst: true));
    expect(find.text(l10n(t).riderDoneError), findsOneWidget);
    expect(find.text(l10n(t).riderDoneRetry), findsOneWidget);
  });

  testWidgets('see older asks for the cursor of the last row and then goes', (
    t,
  ) async {
    final repo = FakeHistory(
      first: page(entries(30)),
      more: page(entries(2, topId: 70)),
    );
    await pump(t, repo);
    await t.scrollUntilVisible(find.text(l10n(t).riderDoneOlder), 400);
    await t.tap(find.text(l10n(t).riderDoneOlder));
    await t.pumpAndSettle();
    expect(repo.calls, [null, 71]);
    expect(find.text(l10n(t).riderDoneOlder), findsNothing);
  });
}
