import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/features/customer/home_wiring.dart';
import 'package:notifications/notifications.dart';
import 'package:notifications/notifications_testing.dart';

/// A push service over the module's fakes: a phone nobody has asked yet.
PushService _service(
  FakePushGateway gateway,
  FakeDeviceTokenRegistry registry,
) => PushService(gateway: gateway, registry: registry, platform: 'android');

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: const [
      ...NotificationsLocalizations.localizationsDelegates,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: NotificationsLocalizations.supportedLocales,
    home: Scaffold(body: child),
  ),
);

Widget _home({required bool isGuest, required PushService? push}) => hostedHome(
  isGuest: isGuest,
  push: push,
  onOpenOrder: (_) {},
  home: const Text('home'),
);

/// A customer who signs in and browses never reaches order tracking, so the
/// ask cannot live only there: Home is where a signed-in customer is asked,
/// once, and where granting registers the phone (Ali, 17 Dec 2026).
void main() {
  testWidgets('a signed-in home asks once, then registers the phone', (
    tester,
  ) async {
    final gateway = FakePushGateway();
    final registry = FakeDeviceTokenRegistry();
    await _pump(
      tester,
      _home(isGuest: false, push: _service(gateway, registry)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Order updates'), findsOneWidget);
    expect(gateway.requests, 0, reason: 'our words come before the system ask');

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(gateway.requests, 1);
    expect(registry.registered, ['android:token-1']);
    expect(find.text('Order updates'), findsNothing);
  });

  testWidgets('a guest home never asks', (tester) async {
    final gateway = FakePushGateway();
    final registry = FakeDeviceTokenRegistry();
    await _pump(
      tester,
      _home(isGuest: true, push: _service(gateway, registry)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Order updates'), findsNothing);
    expect(gateway.requests, 0);
    expect(registry.registered, isEmpty);
  });

  testWidgets('a build with no push service hosts nothing', (tester) async {
    await _pump(tester, _home(isGuest: false, push: null));
    await tester.pumpAndSettle();

    expect(find.text('Order updates'), findsNothing);
    expect(find.text('home'), findsOneWidget);
  });
}
