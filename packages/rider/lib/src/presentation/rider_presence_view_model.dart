import 'package:flutter/foundation.dart';

import '../domain/rider_account.dart';

/// The online pill: shows only what the server holds. A write that fails or is
/// refused leaves the state as it was and says why.
class RiderPresenceViewModel extends ChangeNotifier {
  RiderPresenceViewModel({
    required this._account,
    required this._hasUnfinished,
    this._isHidden = _never,
  });

  static bool _never() => false;

  final RiderAccountRepository _account;

  /// The one "unfinished" answer ([RiderOrdersSnapshot.unfinished]): true,
  /// false, or null when not known.
  final bool? Function() _hasUnfinished;

  /// True when the server counts an unfinished order the list does not show.
  final bool Function() _isHidden;

  bool? _online;
  bool _noRiderRow = false;
  bool _loadFailed = false;
  bool _reading = false;
  bool _busy = false;
  RiderRefusalCode? _refusal;
  bool _writeFailed = false;
  bool _disposed = false;

  /// Null until the server has answered; the pill is hidden until then.
  bool? get online => _online;
  bool get busy => _busy;

  /// The server has no riders row for this user. The pill stays hidden and the
  /// screen says so on load, instead of showing Offline and failing on a tap.
  bool get noRiderRow => _noRiderRow;

  /// The first read threw, so the state is not known. The pill then shows an
  /// explicit unknown state with a retry, never nothing.
  bool get loadFailed => _loadFailed && _online == null && !_noRiderRow;

  /// A read is in flight.
  bool get reading => _reading;

  /// The refusal is for an unfinished order the list cannot show.
  bool get refusalIsHidden =>
      _refusal == RiderRefusalCode.activePart && _isHidden();

  /// The code the server refused with, for the banner. Never chosen by the
  /// client.
  RiderRefusalCode? get refusal => _refusal;

  /// A write failed without a refusal (offline): "Didn't change. Try again."
  bool get writeFailed => _writeFailed;

  /// Going offline asks first unless an unfinished order is known. With one,
  /// the server is asked straight away and its refusal is shown. Not known
  /// asks first and lets the server's answer decide.
  bool get needsConfirmToGoOffline =>
      _online == true && _hasUnfinished() != true;

  /// Reads the server's flag. A read during a write is skipped: the write's
  /// own answer is newer.
  Future<void> load() async {
    if (_busy || _reading) return;
    _reading = true;
    _notify();
    try {
      final state = await _account.isOnline();
      _noRiderRow = state == null;
      _online = state;
      _loadFailed = false;
    } on Object {
      // never guessed: a known state stays, an unknown one shows the retry
      _loadFailed = true;
    }
    _reading = false;
    _notify();
  }

  void clearNotice() {
    _refusal = null;
    _writeFailed = false;
    _notify();
  }

  Future<void> goOnline() => _write(online: true);

  Future<void> goOffline() => _write(online: false);

  Future<void> _write({required bool online}) async {
    if (_busy) return;
    _busy = true;
    _refusal = null;
    _writeFailed = false;
    _notify();
    try {
      _online = await _account.setOnline(online: online);
    } on RiderRefusal catch (e) {
      _refusal = e.code;
    } on Object {
      _writeFailed = true;
    }
    _busy = false;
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
