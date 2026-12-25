import 'push_message.dart';
import 'push_permission.dart';

/// The phone side of push: permission, the FCM token and incoming pushes.
/// One implementation wraps Firebase Messaging; tests use a fake.
abstract interface class PushGateway {
  Future<PushPermission> permission();

  /// Shows the system prompt when it can; returns where the permission ends up.
  Future<PushPermission> requestPermission();

  Future<String?> token();

  /// Drops this phone's token so the next account gets a fresh one.
  Future<void> deleteToken();

  Stream<String> get tokenRefreshes;

  /// Lets the system draw a push that arrives while the app is open, instead
  /// of swallowing it. Without it iOS shows nothing in the foreground and an
  /// announcement would be invisible to anyone with the app in front of them.
  Future<void> showInForeground();

  /// Pushes that arrive while the app is open.
  Stream<PushMessage> get foregroundMessages;

  /// Pushes tapped while the app was in the background.
  Stream<PushMessage> get openedMessages;

  /// The push whose tap started the app from closed, once; null after that.
  Future<PushMessage?> takeInitialMessage();
}
