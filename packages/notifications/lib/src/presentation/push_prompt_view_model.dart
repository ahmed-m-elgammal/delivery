import '../domain/push_service.dart';

/// When to ask for notification permission, and what the answer does. The
/// ask comes after the customer reaches order tracking, the moment push has
/// an obvious use, never at first launch.
class PushPromptViewModel {
  PushPromptViewModel(this._service);

  final PushService _service;

  /// True at most once per app session, and only while the system prompt can
  /// still appear (a refusal is final, so we do not ask again).
  Future<bool> shouldAsk() async {
    try {
      if (!await _service.shouldPrompt()) return false;
    } on Exception {
      return false;
    }
    _service.markPrompted();
    return true;
  }

  Future<void> accept() async {
    try {
      await _service.enable();
    } on Exception {
      // push stays off; the order screen works without it
    }
  }
}
