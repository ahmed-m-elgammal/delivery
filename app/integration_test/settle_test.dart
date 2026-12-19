// Settles the app before anything is filmed: launches it on the session the
// warm-up left, answers the notification sheet and closes the offer sheet, then
// leaves. The take that follows starts on a clean home instead of opening on a
// sheet that has to be tapped away on camera.
import 'package:catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile/main.dart' as app;
import 'package:mobile/features/rider/rider_wiring.dart' show riderSide;
import 'package:rider/rider.dart';

import 'support/flow_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('leave the app on a clean home', (tester) async {
    app.main();
    // a restored session can come back on the rider side, which is not a
    // screen the customer take wants to start on
    for (var i = 0; i < 40; i++) {
      if (find.byType(RiderHomeScreen).evaluate().isNotEmpty) {
        say('opened on the rider side; switching to the customer');
        await riderSide.choose(RiderSide.customer);
        break;
      }
      if (find.byType(HomeScreen).evaluate().isNotEmpty) break;
      await tester.pump(const Duration(milliseconds: 500));
    }
    await waitFor(tester, find.byType(HomeScreen), what: 'the home');
    final context = tester.element(find.byType(HomeScreen));
    final catalog = CatalogLocalizations.of(context);
    // the notification sheet answers with "Continue"; the offer sheet closes
    // with "Close". Neither should be on screen when the recording starts.
    for (var i = 0; i < 8; i++) {
      final cont = find.text('Continue');
      final close = find.text(catalog.offerClose);
      if (cont.evaluate().isNotEmpty) {
        await tester.tap(cont.last, warnIfMissed: false);
        await beat(tester, 1500);
        say('answered the notification sheet');
        continue;
      }
      if (close.evaluate().isNotEmpty) {
        await tester.tap(close.last, warnIfMissed: false);
        await beat(tester, 1500);
        say('closed the offer sheet');
        continue;
      }
      break;
    }
    say('settled; screen: ${visibleText(tester)}');
    await beat(tester, 1200);
  });
}
