import 'package:flutter_test/flutter_test.dart';
import 'package:notifications/notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A client with no session and no server behind it: a call that reaches the
/// network fails, so an attempt and a refusal are told apart by whether the
/// call throws.
SupabaseClient _client() => SupabaseClient('http://localhost:1', 'anon-key');

void main() {
  test('a guest registers nothing and never asks the server', () async {
    final registry = SupabaseDeviceTokenRegistry(
      _client(),
      isCustomer: () => false,
    );
    // an attempt would throw: this client has no server to answer
    expect(await registry.register('token-1', 'android'), isFalse);
  });

  test('a customer session does send the token', () async {
    final registry = SupabaseDeviceTokenRegistry(
      _client(),
      isCustomer: () => true,
    );
    await expectLater(
      registry.register('token-1', 'android'),
      throwsA(isA<Exception>()),
      reason: 'the call is made, and this client has no server',
    );
  });

  test('the default answer comes from the session: none means a guest', () async {
    // a guest is an anonymous Supabase user, so a client with no session is one
    final registry = SupabaseDeviceTokenRegistry(_client());
    expect(await registry.register('token-1', 'android'), isFalse);
  });
}
