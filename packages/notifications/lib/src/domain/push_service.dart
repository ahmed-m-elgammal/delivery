import 'dart:async';

import 'device_token_registry.dart';
import 'push_gateway.dart';
import 'push_message.dart';
import 'push_permission.dart';

/// Keeps this phone's push token registered for the signed-in customer and
/// hands incoming pushes to the app. It never shows UI: the views listen.
class PushService {
  PushService({
    required this._gateway,
    required this._registry,
    required this.platform,
    String Function()? locale,
  }) : _locale = locale ?? (() => 'ar');

  final PushGateway _gateway;
  final DeviceTokenRegistry _registry;

  /// `android` or `ios`, as the device_tokens table spells it.
  final String platform;

  /// The language this phone is showing, ar or en, sent with the token so an
  /// announcement reaches it in the language it reads (0338).
  final String Function() _locale;

  StreamSubscription<String>? _refreshes;
  String? _registered;
  bool _promptedThisSession = false;

  Stream<PushMessage> get foreground => _gateway.foregroundMessages;
  Stream<PushMessage> get opened => _gateway.openedMessages;
  Future<PushMessage?> takeInitialMessage() => _gateway.takeInitialMessage();

  Future<PushPermission> permission() => _gateway.permission();

  /// Whether to show our own explanation now: only when the system prompt can
  /// still appear, and once per app session so "Not now" is not nagged.
  Future<bool> shouldPrompt() async {
    if (_promptedThisSession) return false;
    return await _gateway.permission() == PushPermission.notAsked;
  }

  void markPrompted() => _promptedThisSession = true;

  /// Call once the customer is signed in. Registers the token when the
  /// permission is already granted and keeps it fresh. Never throws: a failed
  /// registration is retried on the next start or token refresh.
  Future<void> start() async {
    // a push that arrives with the app open must still be seen: an
    // announcement is written to be read, and the system hides it otherwise
    await _gateway.showInForeground();
    if (await _gateway.permission() != PushPermission.granted) return;
    await _sync();
    _refreshes ??= _gateway.tokenRefreshes.listen(_register);
  }

  /// The customer said yes to our explanation: show the system prompt and, if
  /// it is granted, register.
  Future<PushPermission> enable() async {
    final result = await _gateway.requestPermission();
    if (result == PushPermission.granted) await start();
    return result;
  }

  /// Sign-out: remove this phone's token so the next account on it gets none
  /// of this customer's pushes.
  Future<void> signOut() async {
    final token = _registered ?? await _safeToken();
    await _refreshes?.cancel();
    _refreshes = null;
    _registered = null;
    if (token == null) return;
    try {
      await _registry.unregister(token);
      await _gateway.deleteToken();
    } on Exception {
      // the server drops dead tokens on its own when a push to it fails
    }
  }

  Future<void> _sync() async {
    final token = await _safeToken();
    if (token != null) await _register(token);
  }

  Future<String?> _safeToken() async {
    try {
      return await _gateway.token();
    } on Exception {
      return null;
    }
  }

  Future<void> _register(String token) async {
    if (token == _registered) return;
    try {
      // only a token the server actually stored counts as registered, so a
      // guest session does not swallow the token the next real sign-in needs
      if (await _registry.register(token, platform, locale: _locale())) {
        _registered = token;
      }
    } on Exception {
      // offline or signed out: tried again on the next start or refresh
    }
  }
}
