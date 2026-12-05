import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/rider/rider_wiring.dart';
import 'package:mobile/main.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

/// Opens the app's own tracking route the way a customer reaches it: guest
/// home, then Track on the active order card. Not a screen the test builds
/// itself, because the defect this covers lives in the composition root.
Future<void> _openTracking(WidgetTester tester) async {
  await tester.pumpWidget(
    MarketakApp(locale: const Locale('en'), theme: brandTestTheme()),
  );
  await tester.pump();
  // splash hold is 2.2s and its Lottie never settles
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.tap(find.text('Explore as guest'));
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(milliseconds: 500));
  // the catalog home loads its fixtures after AppDuration.medium
  await tester.pump(AppDuration.medium);
  await tester.pump();

  await tester.tap(find.text('Track'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
}

void main() {
  setUpAll(AppMotion.turnOffForTests);
  tearDownAll(AppMotion.turnOnForTests);
  tearDown(() => useRiderAccess(null));

  testWidgets('the tracking route hands the Help controls the app launcher', (
    t,
  ) async {
    final opened = <Uri>[];
    useRiderAccess(null, openLink: opened.add);

    await _openTracking(t);

    final screen = t.widget<OrderTrackingScreen>(
      find.byType(OrderTrackingScreen),
    );
    // main.dart must pass the launcher it already holds, or every Help
    // control renders dead on every state of a real order (review F1).
    expect(screen.onOpenLink, isNotNull);
    screen.onOpenLink!(Uri.parse('https://wa.me/201000000000'));
    expect(opened.single, Uri.parse('https://wa.me/201000000000'));
  });
}
