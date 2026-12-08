// The pool card for a bag with nothing to prepare (0131). Such a bag is in the
// pool from placement (0121) and has no ready time by design, so the card used
// to read "Ready time unknown" on the screen where a rider decides whether to
// take it. It now says what is true, in the register the rider is spoken to in.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_pool.dart';

void main() {
  Widget host(Widget child, Locale l) => MaterialApp(
    locale: l,
    theme: brandTestTheme(),
    localizationsDelegates: RiderLocalizations.localizationsDelegates,
    supportedLocales: RiderLocalizations.supportedLocales,
    home: child,
  );

  Future<void> show(WidgetTester t, FakePool pool, Locale l) async {
    await t.pumpWidget(host(
      Scaffold(
        body: SingleChildScrollView(
          child: RiderPoolSection(pool: pool, onClaimed: () async {}),
        ),
      ),
      l,
    ));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('a bag with nothing to prepare says so instead of unknown', (t) async {
    await show(
      t,
      FakePool([
        poolPayload(orders: [
          poolCard(readyAt: null, needsPreparation: false),
        ]),
      ]),
      const Locale('en'),
    );
    expect(find.text('Nothing to prepare, collect it now'), findsOneWidget);
    expect(find.text('Ready time unknown'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('and says it in Arabic, in the Egyptian the rider is spoken to in',
      (t) async {
    await show(
      t,
      FakePool([
        poolPayload(orders: [
          poolCard(readyAt: null, needsPreparation: false),
        ]),
      ]),
      const Locale('ar'),
    );
    expect(find.text('مفيش حاجة تتحضّر، استلم على طول'), findsOneWidget);
    expect(find.text('مش عارفين وقت الجاهزية'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a bag that does need preparing keeps its ready clock', (t) async {
    await show(t, FakePool([poolPayload()]), const Locale('en'));
    expect(find.text('Ready time unknown'), findsNothing);
    expect(find.text('Nothing to prepare, collect it now'), findsNothing);
    expect(find.textContaining('Ready'), findsWidgets);
    await t.pumpWidget(const SizedBox());
  });

  test('a payload from an older server keeps the old wording', () {
    // absent means unknown, not "nothing to prepare": the card must not claim a
    // bag can be collected when the server never said so
    final json = poolCard(readyAt: null)..remove('needs_preparation');
    expect(RiderPoolOrder.fromJson(json).needsPreparation, isTrue);
    expect(RiderPoolOrder.fromJson(poolCard(needsPreparation: false)).needsPreparation,
        isFalse);
  });
}
