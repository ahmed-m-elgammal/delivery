import 'dart:convert';

import 'package:auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// The settings body Supabase answers with: the providers that are on.
String _settings({bool apple = false, bool google = true}) {
  return jsonEncode({
    'external': {
      'email': true,
      'google': google,
      'apple': apple,
      'anonymous_users': true,
    },
  });
}

SupabaseProviderAvailability _availability(
  MockClient client, {
  Duration timeout = const Duration(seconds: 4),
}) {
  return SupabaseProviderAvailability(
    url: 'https://example.supabase.co',
    publishableKey: 'sb_publishable_test',
    client: client,
    timeout: timeout,
  );
}

void main() {
  group('the settings check', () {
    test('asks the project with the publishable key and reads the switch', () async {
      late http.Request seen;
      final client = MockClient((request) async {
        seen = request;
        return http.Response(_settings(), 200);
      });

      final availability = _availability(client);

      expect(await availability.isEnabled(SocialProvider.apple), isFalse);
      expect(await availability.isEnabled(SocialProvider.google), isTrue);
      expect(seen.url.toString(), 'https://example.supabase.co/auth/v1/settings');
      expect(seen.headers['apikey'], 'sb_publishable_test');
    });

    test('a project url with a trailing slash asks the same address', () async {
      late Uri seen;
      final client = MockClient((request) async {
        seen = request.url;
        return http.Response(_settings(apple: true), 200);
      });
      final availability = SupabaseProviderAvailability(
        url: 'https://example.supabase.co/',
        publishableKey: 'k',
        client: client,
      );

      expect(await availability.isEnabled(SocialProvider.apple), isTrue);
      expect(seen.path, '/auth/v1/settings');
    });

    test('a provider the answer does not name is not refused', () async {
      final client = MockClient(
        (_) async => http.Response(jsonEncode({'external': {'email': true}}), 200),
      );
      expect(
        await _availability(client).isEnabled(SocialProvider.apple),
        isTrue,
      );
    });

    test('an answer that is not a 200 does not block the sign-in', () async {
      final client = MockClient(
        (_) async => http.Response('{"code":401,"msg":"no api key"}', 401),
      );
      expect(
        await _availability(client).isEnabled(SocialProvider.apple),
        isTrue,
      );
    });

    test('an answer that is not json does not block the sign-in', () async {
      final client = MockClient((_) async => http.Response('<html>oops', 200));
      expect(
        await _availability(client).isEnabled(SocialProvider.apple),
        isTrue,
      );
    });

    test('a body with no external block does not block the sign-in', () async {
      final client = MockClient(
        (_) async => http.Response(jsonEncode({'email': true}), 200),
      );
      expect(
        await _availability(client).isEnabled(SocialProvider.apple),
        isTrue,
      );
    });

    test('a network failure does not block the sign-in', () async {
      final client = MockClient(
        (_) async => throw http.ClientException('no route to host'),
      );
      expect(
        await _availability(client).isEnabled(SocialProvider.apple),
        isTrue,
      );
    });

    test('an answer slower than the check does not block the sign-in', () async {
      final client = MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        return http.Response(_settings(), 200);
      });
      final availability = _availability(
        client,
        timeout: const Duration(milliseconds: 10),
      );
      expect(await availability.isEnabled(SocialProvider.apple), isTrue);
    });
  });

  group('the gate', () {
    test('refuses a provider the project has switched off', () async {
      final gate = ProviderGate(
        _availability(MockClient((_) async => http.Response(_settings(), 200))),
      );
      await expectLater(
        gate.check(SocialProvider.apple),
        throwsA(isA<AuthFailed>()),
      );
    });

    test('lets a provider the project has switched on through', () async {
      final gate = ProviderGate(
        _availability(
          MockClient((_) async => http.Response(_settings(apple: true), 200)),
        ),
      );
      await gate.check(SocialProvider.apple);
      await gate.check(SocialProvider.google);
    });

    test('a settings server that cannot answer never refuses a sign-in', () async {
      final gate = ProviderGate(
        _availability(
          MockClient((_) async => throw http.ClientException('offline')),
        ),
      );
      await gate.check(SocialProvider.apple);
    });

    test('a switched-off provider fails as a visible failure, not a dismissal', () async {
      // AuthCancelled stays silent on the login screen; AuthFailed draws the
      // "didn't go through" line. A provider that is off is the second.
      final gate = ProviderGate(
        _availability(MockClient((_) async => http.Response(_settings(), 200))),
      );
      Object? thrown;
      try {
        await gate.check(SocialProvider.apple);
      } on Object catch (error) {
        thrown = error;
      }
      expect(thrown, isA<AuthFailed>());
      expect(thrown, isNot(isA<AuthCancelled>()));
    });
  });
}
