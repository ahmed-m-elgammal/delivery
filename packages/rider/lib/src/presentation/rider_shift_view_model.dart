import 'package:flutter/foundation.dart';

import '../domain/rider_account.dart';
import '../domain/rider_shift.dart';

enum RiderShiftStatus { loading, ready, error }

/// The "This shift" screen: the period he is in, what it came to, and the one
/// action on it.
///
/// It reads once on open and again on a retry. The figures move when a delivery
/// lands, and a rider is on the orders tab then, so this screen does not poll:
/// opening it is the read, and the closing state is the answer to the end
/// rather than a second read that could disagree with it.
class RiderShiftViewModel extends ChangeNotifier {
  RiderShiftViewModel({required this.shifts});

  final RiderShiftRepository shifts;

  RiderShiftStatus _status = RiderShiftStatus.loading;
  RiderShift? _shift;
  bool _ending = false;
  bool _ended = false;
  RiderRefusalCode? _refusal;
  bool _writeFailed = false;
  bool _disposed = false;

  RiderShiftStatus get status => _status;

  /// The shift the server sent. Null until the first read answers.
  RiderShift? get shift => _shift;

  bool get ending => _ending;

  /// True once this screen ended the shift: the screen then shows the closing
  /// state instead of the running one, from the payload the end returned.
  bool get ended => _ended;

  /// The code the server refused the end with. Never chosen by the client.
  RiderRefusalCode? get refusal => _refusal;

  /// The end failed without a refusal (offline): "Didn't change. Try again."
  bool get writeFailed => _writeFailed;

  Future<void> load() async {
    try {
      _shift = await shifts.load();
      _status = RiderShiftStatus.ready;
    } on Object {
      // a failed refresh over a payload already on screen keeps it; a failed
      // first read is an error, because a zeroed shift would be a claim about
      // his day that nobody made
      if (_shift == null) _status = RiderShiftStatus.error;
    }
    _notify();
  }

  Future<void> retry() {
    _status = RiderShiftStatus.loading;
    _notify();
    return load();
  }

  /// Ends the shift. False when the server refused or the write failed, with
  /// the reason in [refusal] or [writeFailed].
  Future<bool> end() async {
    if (_ending) return false;
    _ending = true;
    _refusal = null;
    _writeFailed = false;
    _notify();
    var ok = false;
    try {
      _shift = await shifts.end();
      _ended = true;
      _status = RiderShiftStatus.ready;
      ok = true;
    } on RiderRefusal catch (e) {
      _refusal = e.code;
    } on Object {
      _writeFailed = true;
    }
    _ending = false;
    _notify();
    return ok;
  }

  void clearNotice() {
    _refusal = null;
    _writeFailed = false;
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
