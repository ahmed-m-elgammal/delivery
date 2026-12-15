import 'package:flutter/foundation.dart';

import '../domain/rider_account.dart';
import '../domain/rider_shift.dart';

/// The presence control: the rider's shift, and - while one is open - whether
/// he is taking work.
///
/// Two questions, one source. A shift is the day: when it started, what the
/// period came to. Online is whether work is coming to him right now. The
/// server writes the two together (0180) and cannot hold an online rider with
/// no shift, so one read of the shift carries both and the control can never
/// show the flag and the period out of step.
///
/// Nothing here is guessed: a failed read leaves an unknown state with a
/// retry, a refused write shows the server's own code, and a write that fails
/// without one says it did not change.
class RiderPresenceViewModel extends ChangeNotifier {
  RiderPresenceViewModel({
    required this._shifts,
    required this._account,
    required this._hasUnfinished,
    this._isHidden = _never,
  });

  static bool _never() => false;

  final RiderShiftRepository _shifts;
  final RiderAccountRepository _account;

  /// The one "unfinished" answer ([RiderOrdersSnapshot.unfinished]): true,
  /// false, or null when not known.
  final bool? Function() _hasUnfinished;

  /// True when the server counts an unfinished order the list does not show.
  final bool Function() _isHidden;

  RiderShift? _shift;
  bool? _online;
  bool _noRiderRow = false;
  bool _loadFailed = false;
  bool _reading = false;
  bool _busy = false;
  RiderRefusalCode? _refusal;
  bool _writeFailed = false;
  bool _disposed = false;

  /// The rider's shift as the server holds it. Null until the first read; a
  /// payload with no shift id means he has never had one, which is "Not on
  /// shift" and not an error.
  RiderShift? get shift => _shift;

  /// Whether he is taking work right now. Null until the server has answered.
  bool? get online => _online;
  bool get busy => _busy;

  /// The server has no riders row for this user. The control says so on load
  /// instead of offering a start that cannot work.
  bool get noRiderRow => _noRiderRow;

  /// The first read threw, so nothing is known. The control then shows an
  /// explicit unknown state with a retry, never nothing.
  bool get loadFailed => _loadFailed && _shift == null && !_noRiderRow;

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

  /// Reads the shift and, with it, the flag. A read during a write is skipped:
  /// the write's own answer is newer.
  Future<void> load() async {
    if (_busy || _reading) return;
    _reading = true;
    _notify();
    try {
      _read(await _shifts.load());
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

  /// Opens a shift. The presence control offers this instead of a pill when
  /// there is no period running, because neither "online" nor "offline" is
  /// true before one starts.
  Future<void> startShift() => _writeShift(_shifts.start);

  Future<void> goOnline() => _writeOnline(online: true);

  Future<void> goOffline() => _writeOnline(online: false);

  void _read(RiderShift shift) {
    _shift = shift;
    _online = shift.isOnline;
    _noRiderRow = !shift.hasRiderRow;
  }

  Future<void> _writeShift(Future<RiderShift> Function() call) async {
    if (_busy) return;
    _busy = true;
    _refusal = null;
    _writeFailed = false;
    _notify();
    try {
      _read(await call());
    } on RiderRefusal catch (e) {
      _refusal = e.code;
    } on Object {
      _writeFailed = true;
    }
    _busy = false;
    _notify();
  }

  /// The toggle, while a shift is open. It never opens or closes a shift
  /// (0180): the start and the end are their own call, and going offline is a
  /// break inside the period, so a tap here cannot change the period the money
  /// is settled against.
  Future<void> _writeOnline({required bool online}) async {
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
