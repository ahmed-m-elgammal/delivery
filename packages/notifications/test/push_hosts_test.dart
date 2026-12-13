import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notifications/notifications.dart';
import 'package:notifications/notifications_testing.dart';
import 'package:shared_ui/shared_ui.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Locale locale = const Locale('en'),
}) => tester.pumpWidget(
  MaterialApp(
    locale: locale,
    localizationsDelegates: const [
      ...NotificationsLocalizations.localizationsDelegates,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: NotificationsLocalizations.supportedLocales,
    home: Scaffold(body: child),
  ),
);

PushService _service(
  FakePushGateway gateway,
  FakeDeviceTokenRegistry registry,
) => PushService(gateway: gateway, registry: registry, platform: 'android');

void main() {
  testWidgets('tracking asks once, in words, then shows the system prompt', (
    tester,
  ) async {
    final gateway = FakePushGateway();
    final registry = FakeDeviceTokenRegistry();
    await _pump(
      tester,
      PushPromptHost(
        service: _service(gateway, registry),
        child: const Text('tracking'),
      ),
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

  testWidgets('the sheet asks for nothing itself: one button, no promise', (
    tester,
  ) async {
    // App Store 5.1.1(iv): a pre-prompt may explain the reason, but it must
    // not solicit the grant or lean on the customer. The grant is the system
    // prompt's to ask, behind this one neutral button.
    await _pump(
      tester,
      PushPromptHost(
        service: _service(FakePushGateway(), FakeDeviceTokenRegistry()),
        child: const Text('tracking'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppButton), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('Not now'), findsNothing);
    expect(
      find.textContaining('notifications so it can tell you'),
      findsOneWidget,
      reason: 'the sheet says why the app asks',
    );
  });

  testWidgets('the rider side explains the same permission in its words', (
    tester,
  ) async {
    final gateway = FakePushGateway();
    await _pump(
      tester,
      PushPromptHost(
        service: _service(gateway, FakeDeviceTokenRegistry()),
        audience: PushAudience.rider,
        child: const Text('rider home'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Order updates'), findsOneWidget);
    expect(
      find.textContaining('a second bag lands on an order you are carrying'),
      findsOneWidget,
    );
  });

  testWidgets('dismissing the sheet asks nothing and registers nothing', (
    tester,
  ) async {
    final gateway = FakePushGateway();
    final registry = FakeDeviceTokenRegistry();
    await _pump(
      tester,
      PushPromptHost(
        service: _service(gateway, registry),
        child: const Text('tracking'),
      ),
    );
    await tester.pumpAndSettle();
    // the sheet has one button, so leaving it is a drag or a tap outside it
    await tester.tapAt(const Offset(400, 40));
    await tester.pumpAndSettle();

    expect(find.text('Order updates'), findsNothing);
    expect(gateway.requests, 0);
    expect(registry.registered, isEmpty);
  });

  testWidgets('a customer who already allowed or refused is not asked', (
    tester,
  ) async {
    for (final state in [PushPermission.granted, PushPermission.denied]) {
      await _pump(
        tester,
        PushPromptHost(
          service: _service(
            FakePushGateway(current: state),
            FakeDeviceTokenRegistry(),
          ),
          child: const Text('tracking'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Order updates'), findsNothing);
    }
  });

  testWidgets('the prompt reads in Arabic, right to left', (tester) async {
    await _pump(
      tester,
      PushPromptHost(
        service: _service(FakePushGateway(), FakeDeviceTokenRegistry()),
        child: const Text('tracking'),
      ),
      locale: const Locale('ar'),
    );
    await tester.pumpAndSettle();
    expect(find.text('تحديثات الطلب'), findsOneWidget);
    expect(find.text('متابعة'), findsOneWidget);
    expect(find.text('مش دلوقتي'), findsNothing);
  });

  testWidgets('no service (demo build) shows the child and nothing else', (
    tester,
  ) async {
    await _pump(tester, const PushPromptHost(child: Text('tracking')));
    await tester.pumpAndSettle();
    expect(find.text('tracking'), findsOneWidget);
    await _pump(
      tester,
      PushHost(onOpenOrder: (_) {}, child: const Text('home')),
    );
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  for (final (locale, body, title) in [
    (const Locale('ar'), 'في الطريق', 'طلبك'),
    (const Locale('en'), 'On the way', 'Your order'),
  ]) {
    testWidgets(
      'an open-app push shows the event alone in ${locale.languageCode}',
      (tester) async {
        final gateway = FakePushGateway(current: PushPermission.granted);
        await _pump(
          tester,
          PushHost(
            service: _service(gateway, FakeDeviceTokenRegistry()),
            onOpenOrder: (_) {},
            child: const Text('home'),
          ),
          locale: locale,
        );
        await tester.pump();
        gateway.foreground.add(const PushMessage(statusCode: 'on_the_way'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // the banner says the event, and the title is not repeated in it
        expect(find.text(body), findsOneWidget);
        expect(find.textContaining(title), findsNothing);
      },
    );
  }

  for (final (locale, line) in [
    (const Locale('ar'), 'شنطة تانية جاهزة في نفس الطلب'),
    (const Locale('en'), 'Another bag is ready on the same order'),
  ]) {
    testWidgets(
      'a second bag says so on the open app in ${locale.languageCode}',
      (tester) async {
        final gateway = FakePushGateway(current: PushPermission.granted);
        await _pump(
          tester,
          PushHost(
            service: _service(gateway, FakeDeviceTokenRegistry()),
            onOpenOrder: (_) {},
            child: const Text('home'),
          ),
          locale: locale,
        );
        await tester.pump();
        gateway.foreground.add(
          const PushMessage(type: 'rider_second_bag', orderId: 'abc'),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text(line), findsOneWidget);
        expect(find.text('New update'), findsNothing);
        expect(find.text('فيه جديد'), findsNothing);
      },
    );
  }

  testWidgets('a tapped push, warm or cold, opens the order once', (
    tester,
  ) async {
    final opened = <String?>[];
    final gateway = FakePushGateway(
      current: PushPermission.granted,
      initial: const PushMessage(statusCode: 'ready', orderId: 'cold'),
    );
    await _pump(
      tester,
      PushHost(
        service: _service(gateway, FakeDeviceTokenRegistry()),
        onOpenOrder: (m) => opened.add(m.orderId),
        child: const Text('home'),
      ),
    );
    await tester.pump();
    gateway.opened.add(const PushMessage(statusCode: 'ready', orderId: 'warm'));
    await tester.pump();
    gateway.opened.add(
      const PushMessage(type: 'rider_second_bag', orderId: 'bag'),
    );
    await tester.pump();
    expect(opened, ['cold', 'warm', 'bag']);
  });
}
