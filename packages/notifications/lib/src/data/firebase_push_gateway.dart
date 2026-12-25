import 'package:firebase_messaging/firebase_messaging.dart';

import '../domain/push_gateway.dart';
import '../domain/push_message.dart';
import '../domain/push_permission.dart';

/// Firebase Cloud Messaging behind the [PushGateway] seam. Firebase must
/// already be initialized (the app does it at startup).
class FirebasePushGateway implements PushGateway {
  FirebasePushGateway([FirebaseMessaging? messaging])
    : _messaging = messaging ?? FirebaseMessaging.instance;

  final FirebaseMessaging _messaging;

  PushPermission _map(AuthorizationStatus status) => switch (status) {
    AuthorizationStatus.authorized ||
    AuthorizationStatus.provisional => PushPermission.granted,
    AuthorizationStatus.denied ||
    AuthorizationStatus.deniedPermanently => PushPermission.denied,
    AuthorizationStatus.notDetermined => PushPermission.notAsked,
  };

  @override
  Future<PushPermission> permission() async =>
      _map((await _messaging.getNotificationSettings()).authorizationStatus);

  @override
  Future<PushPermission> requestPermission() async =>
      _map((await _messaging.requestPermission()).authorizationStatus);

  // The registration-token calls are deprecated in favour of the Installation
  // ID API, but the HTTP v1 send-push function addresses a classic FCM token,
  // which only these calls return.
  @override
  // ignore: deprecated_member_use
  Future<String?> token() => _messaging.getToken();

  @override
  // ignore: deprecated_member_use
  Future<void> deleteToken() => _messaging.deleteToken();

  @override
  // ignore: deprecated_member_use
  Stream<String> get tokenRefreshes => _messaging.onTokenRefresh;

  @override
  Future<void> showInForeground() =>
      _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

  @override
  Stream<PushMessage> get foregroundMessages => FirebaseMessaging.onMessage
      .map((m) => PushMessage.fromData(m.data))
      .where((m) => m != null)
      .cast<PushMessage>();

  @override
  Stream<PushMessage> get openedMessages => FirebaseMessaging.onMessageOpenedApp
      .map((m) => PushMessage.fromData(m.data))
      .where((m) => m != null)
      .cast<PushMessage>();

  @override
  Future<PushMessage?> takeInitialMessage() async {
    final message = await _messaging.getInitialMessage();
    return message == null ? null : PushMessage.fromData(message.data);
  }
}
