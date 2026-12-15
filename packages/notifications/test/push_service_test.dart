import 'package:flutter_test/flutter_test.dart';
import 'package:notifications/notifications.dart';
import 'package:notifications/notifications_testing.dart';

PushService _service(
  FakePushGateway gateway,
  FakeDeviceTokenRegistry registry,
) => PushService(gateway: gateway, registry: registry, platform: 'android');

void main() {
  test('nothing is registered before the customer allows push', () async {
    final gateway = FakePushGateway();
    final registry = FakeDeviceTokenRegistry();
    await _service(gateway, registry).start();
    expect(registry.registered, isEmpty);
    expect(gateway.requests, 0, reason: 'start never shows the system prompt');
  });

  test('allowed push registers the token, and a refresh replaces it', () async {
    final gateway = FakePushGateway(current: PushPermission.granted);
    final registry = FakeDeviceTokenRegistry();
    await _service(gateway, registry).start();
    expect(registry.registered, ['android:token-1']);

    gateway.refreshes.add('token-2');
    await Future<void>.delayed(Duration.zero);
    expect(registry.registered, ['android:token-1', 'android:token-2']);
  });

  test('the same token is not registered twice', () async {
    final gateway = FakePushGateway(current: PushPermission.granted);
    final registry = FakeDeviceTokenRegistry();
    final service = _service(gateway, registry);
    await service.start();
    await service.start();
    expect(registry.registered, hasLength(1));
  });

  test('a token the server did not store is tried again after sign-in', () async {
    final gateway = FakePushGateway(current: PushPermission.granted);
    // a guest session: there is no customer to register this phone for
    final registry = FakeDeviceTokenRegistry()..registers = false;
    final service = _service(gateway, registry);
    await service.start();
    expect(registry.registered, hasLength(1));

    registry.registers = true;
    await service.start();
    expect(
      registry.registered,
      hasLength(2),
      reason: 'the guest session must not count as registered, or the '
          'customer who signs in on this phone gets no push',
    );
  });

  test('enable shows the system prompt and registers on yes', () async {
    final gateway = FakePushGateway();
    final registry = FakeDeviceTokenRegistry();
    final result = await _service(gateway, registry).enable();
    expect(result, PushPermission.granted);
    expect(gateway.requests, 1);
    expect(registry.registered, ['android:token-1']);
  });

  test('a refusal registers nothing and is not asked about again', () async {
    final gateway = FakePushGateway(onRequest: PushPermission.denied);
    final registry = FakeDeviceTokenRegistry();
    final service = _service(gateway, registry);
    await service.enable();
    expect(registry.registered, isEmpty);
    expect(await service.shouldPrompt(), isFalse);
  });

  test(
    'the explanation shows once per session, only when never asked',
    () async {
      final service = _service(FakePushGateway(), FakeDeviceTokenRegistry());
      expect(await service.shouldPrompt(), isTrue);
      service.markPrompted();
      expect(await service.shouldPrompt(), isFalse);

      final granted = _service(
        FakePushGateway(current: PushPermission.granted),
        FakeDeviceTokenRegistry(),
      );
      expect(await granted.shouldPrompt(), isFalse);
    },
  );

  test(
    'a failed registration does not throw and is retried on refresh',
    () async {
      final gateway = FakePushGateway(current: PushPermission.granted);
      final registry = FakeDeviceTokenRegistry()..failing = true;
      await _service(gateway, registry).start();
      expect(registry.registered, isEmpty);

      registry.failing = false;
      gateway.refreshes.add('token-1');
      await Future<void>.delayed(Duration.zero);
      expect(registry.registered, ['android:token-1']);
    },
  );

  test('sign-out removes this phone token', () async {
    final gateway = FakePushGateway(current: PushPermission.granted);
    final registry = FakeDeviceTokenRegistry();
    final service = _service(gateway, registry);
    await service.start();
    await service.signOut();
    expect(registry.unregistered, ['token-1']);
    expect(gateway.deletes, 1);
  });

  test('a second bag is read, with the order it belongs to', () {
    final bag = PushMessage.fromData({
      'type': 'rider_second_bag',
      'status_code': '',
      'order_id': 'abc',
    });
    expect(bag, isNotNull);
    expect(bag!.isRiderSecondBag, isTrue);
    expect(bag.statusCode, isNull, reason: 'nothing about the status changed');
    expect(bag.orderId, 'abc');
    expect(
      PushMessage.fromData({'type': 'rider_second_bag', 'order_id': ''}),
      isNull,
      reason: 'a tap has nowhere to go without the order',
    );
    expect(
      PushMessage.fromData({'type': 'promo', 'order_id': 'abc'}),
      isNull,
      reason: 'an unknown type is still dropped',
    );
  });

  test('an order status push is read, and one with no step is not', () {
    expect(PushMessage.fromData({'type': 'promo', 'status_code': 'x'}), isNull);
    expect(PushMessage.fromData({'type': 'order_status'}), isNull);
    final message = PushMessage.fromData({
      'type': 'order_status',
      'status_code': 'on_the_way',
      'order_id': 'abc',
    });
    expect(message!.statusCode, 'on_the_way');
    expect(message.orderId, 'abc');
    expect(
      PushMessage.fromData({
        'type': 'order_status',
        'status_code': 'placed',
        'order_id': '',
      })!.orderId,
      isNull,
    );
  });
}
