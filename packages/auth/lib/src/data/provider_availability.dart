import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../domain/auth_exceptions.dart';
import 'auth_backend.dart';

/// Which external providers the auth server has switched on.
///
/// Supabase answers `GET /auth/v1/settings` with
/// `{"external": {"apple": false, "google": true, ...}}`. That is the only
/// way the app can tell a provider page that will fail from a page the user
/// opened and closed: the SDK builds the authorize URL locally, so a provider
/// that is switched off answers 400 inside the browser tab and nothing ever
/// comes back to the app.
abstract interface class ProviderAvailability {
  /// True when the auth server would accept this provider's sign-in.
  Future<bool> isEnabled(SocialProvider provider);
}

/// Asks the project's own settings endpoint, with the same publishable key
/// the rest of the client uses.
class SupabaseProviderAvailability implements ProviderAvailability {
  SupabaseProviderAvailability({
    required this.url,
    required this.publishableKey,
    http.Client? client,
    this.timeout = AppDuration.providerCheck,
  }) : _client = client ?? http.Client();

  /// The project URL, the same value the client was started with.
  final String url;

  /// The publishable key. Public by design: it ships in the app.
  final String publishableKey;

  /// How long the check may take before the sign-in goes ahead without it.
  final Duration timeout;

  final http.Client _client;

  @override
  Future<bool> isEnabled(SocialProvider provider) async {
    try {
      final base = url.endsWith('/')
          ? url.substring(0, url.length - 1)
          : url;
      final response = await _client
          .get(
            Uri.parse('$base/auth/v1/settings'),
            headers: {'apikey': publishableKey},
          )
          .timeout(timeout);
      if (response.statusCode != 200) return true;
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) return true;
      final external = decoded['external'];
      if (external is! Map) return true;
      // an absent key is not a "no": only an explicit false refuses
      return external[provider.name] != false;
    } on Object {
      // a check that cannot answer must never block a sign-in: the page is
      // opened and its own answer is the one that counts
      return true;
    }
  }
}

/// Refuses to open a provider page the project has switched off.
///
/// Without it a switched-off provider is indistinguishable from a dismissed
/// sheet: the browser shows the server's 400, the deep link never arrives,
/// and the screen waits out the round-trip timeout and says nothing.
class ProviderGate {
  const ProviderGate(this._availability);

  final ProviderAvailability _availability;

  /// True when the server would accept this provider's sign-in. The native
  /// path asks this itself, because a provider that is switched off has to be
  /// named on the screen rather than opening a sheet that then fails.
  Future<bool> allows(SocialProvider provider) => _availability.isEnabled(provider);

  /// Throws [AuthFailed] (the visible "didn't go through" line) when the
  /// server would refuse this provider, and returns when it would not.
  Future<void> check(SocialProvider provider) async {
    if (await allows(provider)) return;
    // log text, never shown to the user (AGENTS.md rule 2)
    if (kDebugMode) {
      debugPrint('auth: ${provider.name} is switched off on the auth server');
    }
    throw const AuthFailed();
  }
}
