import 'package:flutter/foundation.dart';

import '../domain/rider_account.dart';

enum RiderDeletionStatus { idle, sending, sent, refused, failed }

/// The deletion request screen. Sending twice is impossible: once sent, or
/// while sending, a second call does nothing.
class RiderDeletionViewModel extends ChangeNotifier {
  RiderDeletionViewModel({required this._account});

  final RiderAccountRepository _account;

  RiderDeletionStatus _status = RiderDeletionStatus.idle;
  RiderRefusalCode? _refusal;
  bool _disposed = false;

  RiderDeletionStatus get status => _status;

  /// The code the server refused with; the screen shows that code's sentence.
  RiderRefusalCode? get refusal => _refusal;

  Future<void> send() async {
    if (_status == RiderDeletionStatus.sending ||
        _status == RiderDeletionStatus.sent) {
      return;
    }
    _status = RiderDeletionStatus.sending;
    _refusal = null;
    _notify();
    try {
      await _account.requestDeletion();
      _status = RiderDeletionStatus.sent;
    } on RiderRefusal catch (e) {
      _refusal = e.code;
      _status = RiderDeletionStatus.refused;
    } on Object {
      _status = RiderDeletionStatus.failed;
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
