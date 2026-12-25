import 'dart:async';

import '../domain/device_token_registry.dart';
import '../domain/push_gateway.dart';
import '../domain/push_message.dart';
import '../domain/push_permission.dart';

/// A scripted phone for tests and demo builds.
class FakePushGateway implements PushGateway {
  FakePushGateway({
    this.current = PushPermission.notAsked,
    this.onRequest = PushPermission.granted,
    this.currentToken = 'token-1',
    this.initial,
  });

  PushPermission current;

  /// What the system prompt ends up as when [requestPermission] is called.
  PushPermission onRequest;
  String? currentToken;
  PushMessage? initial;
  int requests = 0;
  int deletes = 0;

  final refreshes = StreamController<String>.broadcast();
  final foreground = StreamController<PushMessage>.broadcast();
  final opened = StreamController<PushMessage>.broadcast();

  @override
  Future<PushPermission> permission() async => current;

  @override
  Future<PushPermission> requestPermission() async {
    requests++;
    if (current == PushPermission.notAsked) current = onRequest;
    return current;
  }

  @override
  Future<String?> token() async => currentToken;

  @override
  Future<void> deleteToken() async => deletes++;

  @override
  Stream<String> get tokenRefreshes => refreshes.stream;

  /// How many times the app asked the system to draw foreground pushes.
  int shownInForeground = 0;

  @override
  Future<void> showInForeground() async {
    shownInForeground++;
  }

  @override
  Stream<PushMessage> get foregroundMessages => foreground.stream;

  @override
  Stream<PushMessage> get openedMessages => opened.stream;

  @override
  Future<PushMessage?> takeInitialMessage() async {
    final message = initial;
    initial = null;
    return message;
  }
}

/// Records what would be stored.
class FakeDeviceTokenRegistry implements DeviceTokenRegistry {
  final registered = <String>[];

  /// The language each registration carried, in order: null when the caller
  /// passed none, which is the old app that has not learned to say.
  final locales = <String?>[];
  final unregistered = <String>[];
  bool failing = false;

  /// False stands for a session with no customer to register the token for,
  /// such as a guest.
  bool registers = true;

  @override
  Future<bool> register(String token, String platform, {String? locale}) async {
    if (failing) throw Exception('offline');
    registered.add('$platform:$token');
    locales.add(locale);
    return registers;
  }

  @override
  Future<void> unregister(String token) async {
    if (failing) throw Exception('offline');
    unregistered.add(token);
  }
}
