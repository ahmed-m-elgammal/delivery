import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';

import 'order_tracking_screen_support.dart';

/// The cancel row on the tracking screen: open until a shop takes the order,
/// and once it is closed, the row names the reason it is closed (0363).
void main() {
  late final OrdersLocalizations en;
  setUpAll(() async {
    AppMotion.turnOffForTests();
    en = await enLocalizations();
  });
  tearDownAll(AppMotion.turnOnForTests);

  testWidgets('Cancel asks first, then cancels the whole order', (t) async {
    final repo = ScreenRepository(
      detailOf([
        partOf('V', ['placed']),
      ]),
    );
    await pumpScreen(t, repo);

    await t.tap(find.text('Cancel order'));
    await t.pumpAndSettle();
    expect(find.text('Cancel this order?'), findsOneWidget);
    expect(repo.cancelCalls, 0);

    await t.tap(find.widgetWithText(TextButton, 'Cancel order'));
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await t.pumpAndSettle();
    expect(repo.cancelCalls, 1);
  });

  testWidgets('Cancel is a plain line once the vendor accepted', (t) async {
    final repo = ScreenRepository(
      detailOf([
        partOf('V', ['placed', 'accepted']),
      ]),
    );
    await pumpScreen(t, repo);

    expect(
      find.ancestor(
        of: find.text('Cancel order'),
        matching: find.byType(InkWell),
      ),
      findsNothing,
    );
    expect(find.text(en.cancelUnavailable), findsOneWidget);
  });

  testWidgets('a refused tap closes the row on the shop\'s answer', (t) async {
    // The screen believed the cancel was open - a flag it could not read, on an
    // order a shop had already taken - so the tap is what tells it otherwise.
    // After that the row must say so, not offer the same tap again.
    final repo = ScreenRepository(
      detailOf([
        partOf('V', ['placed']),
      ]),
    )..refuse = CancelRefusal.shopAccepted;
    await pumpScreen(t, repo);

    await t.tap(find.text('Cancel order'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(TextButton, 'Cancel order'));
    await t.pumpAndSettle();

    expect(repo.cancelCalls, 0);
    expect(find.text(en.cancelUnavailable), findsOneWidget);
    expect(find.text('Cancel order'), findsNothing);
    // not the retry line: trying again cannot work, so we do not ask
    expect(find.text(en.cancelFailed), findsNothing);
  });

  testWidgets('a dropped connection keeps the button and asks to try again', (
    t,
  ) async {
    final repo = ScreenRepository(
      detailOf([
        partOf('V', ['placed']),
      ]),
    )..refuse = CancelRefusal.retry;
    await pumpScreen(t, repo);

    await t.tap(find.text('Cancel order'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(TextButton, 'Cancel order'));
    await t.pumpAndSettle();

    expect(find.text(en.cancelFailed), findsOneWidget);
    expect(find.text('Cancel order'), findsOneWidget);
    expect(find.text(en.cancelUnavailable), findsNothing);
  });

  testWidgets('closed by the rider, the row says the order is on its way', (
    t,
  ) async {
    // the frame QA looked at: one bag delivered, one in the rider's hands. The
    // shop is not the reason the cancel is closed there (0363).
    final repo = ScreenRepository(
      detailOf([
        partOf('A', [
          'placed',
          'accepted',
          'preparing',
          'ready',
          'picked_up',
          'on_the_way',
          'delivered',
        ]),
        partOf('B', [
          'placed',
          'accepted',
          'preparing',
          'ready',
          'picked_up',
          'on_the_way',
        ]),
      ]),
    );
    await pumpScreen(t, repo);

    expect(find.text(en.cancelUnavailableOnItsWay), findsOneWidget);
    expect(find.text(en.cancelUnavailable), findsNothing);
  });

  testWidgets('a finished order carries no cancel card', (t) async {
    const finished = [
      [
        'placed',
        'accepted',
        'preparing',
        'ready',
        'picked_up',
        'on_the_way',
        'delivered',
      ],
      ['placed', 'cancelled'],
      ['placed', 'rejected'],
    ];
    for (final codes in finished) {
      await pumpScreen(t, ScreenRepository(detailOf([partOf('V', codes)])));
      expect(
        find.text(en.cancelUnavailable),
        findsNothing,
        reason: 'on a ${codes.last} order',
      );
      expect(find.text('Cancel order'), findsNothing, reason: codes.last);
    }
  });

  testWidgets('an order still moving keeps the cancel line', (t) async {
    await pumpScreen(
      t,
      ScreenRepository(
        detailOf([
          partOf('V', ['placed', 'accepted']),
        ]),
      ),
    );
    expect(find.text(en.cancelUnavailable), findsOneWidget);
  });
}
