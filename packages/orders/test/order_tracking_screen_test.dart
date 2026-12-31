import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'order_tracking_screen_support.dart';

void main() {
  setUpAll(AppMotion.turnOffForTests);
  tearDownAll(AppMotion.turnOnForTests);

  testWidgets('three vendors fit without overflow at phone width', (t) async {
    final repo = ScreenRepository(
      detailOf([
        partOf('Abu Tarek Restaurant', ['placed']),
        partOf('Zaghloul Market', ['placed']),
        partOf('Al Salam Pharmacy', ['placed']),
      ]),
    );
    await pumpScreen(t, repo, size: const Size(320, 1400));
    expect(t.takeException(), isNull);
    expect(find.text('Al Salam Pharmacy'), findsWidgets);
  });

  testWidgets('item and vendor counts use plural forms', (t) async {
    final repo = ScreenRepository(
      detailOf([
        partOf('Zaghloul Market', ['placed']),
      ]),
    );
    await pumpScreen(t, repo);
    expect(find.textContaining('1 shop ·'), findsOneWidget);
    expect(find.textContaining('1 item'), findsWidgets);
    expect(find.textContaining('1 items'), findsNothing);
  });

  testWidgets('no support control until a number exists', (t) async {
    final repo = ScreenRepository(
      detailOf([
        partOf('V', ['placed']),
      ]),
    );
    await pumpScreen(t, repo, onOpenLink: (_) {});
    // a control that does nothing is worse than no control: with no number
    // configured neither the app bar nor the footer offers one
    expect(find.text('Help'), findsNothing);
    expect(find.text('Call us'), findsNothing);
    expect(find.text('WhatsApp us'), findsNothing);
  });

  testWidgets('Call us dials the support number', (t) async {
    Uri? opened;
    final repo = ScreenRepository(
      detailOf([
        partOf('V', ['placed']),
      ], number: '+201025846123'),
    );
    await pumpScreen(t, repo, onOpenLink: (uri) => opened = uri);

    await t.tap(find.text('Call us'));

    expect(opened.toString(), 'tel:+201025846123');
  });

  testWidgets('WhatsApp us opens the support number with the order', (t) async {
    Uri? opened;
    final repo = ScreenRepository(
      detailOf([
        partOf('V', ['placed']),
      ], number: '+201025846123'),
    );
    await pumpScreen(t, repo, onOpenLink: (uri) => opened = uri);

    await t.tap(find.text('WhatsApp us'));

    expect(opened!.host, 'wa.me');
    expect(opened!.path, '/201025846123');
    expect(opened!.queryParameters['text'], contains('1042'));
  });

  testWidgets('the app bar carries the title and the back arrow, nothing else', (
    t,
  ) async {
    final repo = ScreenRepository(
      detailOf([
        partOf('V', ['placed']),
      ], number: '+201000000000'),
    );
    await pumpScreen(t, repo, onOpenLink: (_) {});

    // Ali, 31 Dec 2026, on a screenshot of a live order: the Help pill and the
    // call icon come off the tracking app bar. The contact row under the
    // timeline is the one place a customer reaches us from, so the bar keeps
    // its title and the back arrow and nothing else.
    final bar = t.widget<AppBar>(
      find.byWidgetPredicate((widget) => widget is AppBar),
    );
    expect(bar.actions ?? const <Widget>[], isEmpty);
    expect(find.text('Help'), findsNothing);
  });

  testWidgets('a cancelled order ends its timeline on Cancelled', (t) async {
    final repo = ScreenRepository(
      detailOf([
        partOf('V', ['placed', 'cancelled']),
      ]),
    );
    await pumpScreen(t, repo);

    expect(find.text('Cancelled'), findsWidgets);
    expect(find.text('Delivered'), findsNothing);
  });

  testWidgets('the estimate shows while moving, hides when all stopped', (
    t,
  ) async {
    await pumpScreen(
      t,
      ScreenRepository(
        detailOf([
          partOf('V', ['placed']),
        ]),
      ),
    );
    expect(find.text('Estimated time'), findsOneWidget);
  });

  testWidgets('every part cancelled or rejected hides the estimate', (t) async {
    final repo = ScreenRepository(
      detailOf([
        partOf('A', ['placed', 'cancelled']),
        partOf('B', ['placed', 'rejected']),
      ]),
    );
    await pumpScreen(t, repo);
    expect(find.text('Estimated time'), findsNothing);
    expect(find.textContaining('About 25 min'), findsNothing);
  });

  testWidgets('one part still moving keeps the estimate', (t) async {
    final repo = ScreenRepository(
      detailOf([
        partOf('A', ['placed', 'rejected']),
        partOf('B', ['placed']),
      ]),
    );
    await pumpScreen(t, repo);
    expect(find.text('Estimated time'), findsOneWidget);
  });

  testWidgets('no live order shows the empty state with an action', (t) async {
    await pumpScreen(t, ScreenRepository(null));
    expect(find.text('No live order'), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);
  });

  testWidgets('no launcher draws no control; with one, both reach it', (
    t,
  ) async {
    const number = '+201000000000';

    // a configured number but no launcher: nothing can open, so neither
    // control is drawn at all rather than drawn dead
    await pumpScreen(
      t,
      ScreenRepository(
        detailOf([
          partOf('V', ['placed']),
        ], number: number),
      ),
    );
    expect(find.text('Help'), findsNothing);
    expect(find.text('Call us'), findsNothing);
    expect(find.text('WhatsApp us'), findsNothing);

    // with the app's launcher the contact row dials and its WhatsApp control
    // carries the order number
    final opened = <Uri>[];
    await pumpScreen(
      t,
      ScreenRepository(
        detailOf([
          partOf('V', ['placed']),
        ], number: number),
      ),
      onOpenLink: opened.add,
    );
    await t.tap(find.text('Call us'));
    await t.tap(find.text('WhatsApp us'));

    expect(opened, hasLength(2));
    expect(opened.first.toString(), 'tel:+201000000000');
    for (final link in opened.skip(1)) {
      expect(link.host, 'wa.me');
      expect(link.path, '/201000000000');
      expect(link.queryParameters['text'], contains('1042'));
    }
  });
}
