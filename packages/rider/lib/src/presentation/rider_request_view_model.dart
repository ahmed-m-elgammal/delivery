import 'package:flutter/foundation.dart';

import '../domain/rider_request.dart';

/// The request screen's state: which row the account has, and the two writes the
/// screen can make, ask and cancel.
///
/// A second tap does nothing while one write is in flight, and an approved
/// account can do neither: the answer is Ali's, and this screen only ever asks,
/// takes a pending request back, or shows what he decided. What the screen
/// shows after a write is the row the server holds, read again, never this
/// model's guess at it.
class RiderRequestViewModel extends ChangeNotifier {
  /// The code path is found in [repository] when it has one: the real
  /// repository implements [RiderCodeRedeemer], and a fake that does not simply
  /// leaves the screen with no code field.
  RiderRequestViewModel({
    required RiderRequestRepository repository,
    RiderCodeRedeemer? codes,
  }) : _repository = repository,
       // the cast is what the type system needs, not the runtime: promotion
       // cannot reach here because RiderCodeRedeemer is not a subtype of
       // RiderRequestRepository, they are two interfaces one class implements
       _codes =
           codes ??
           (repository is RiderCodeRedeemer
               ? repository as RiderCodeRedeemer
               : null);

  final RiderRequestRepository _repository;

  /// Null on a build with no backend, and then the screen draws no code field.
  final RiderCodeRedeemer? _codes;

  RiderRequestSnapshot? _snapshot;
  bool _failed = false;
  bool _sending = false;
  bool _cancelling = false;
  bool _sendFailed = false;
  RiderRequestRefusalCode? _refusal;
  bool _disposed = false;
  String _code = '';
  bool _redeeming = false;

  /// Null until the first read finishes.
  RiderRequestSnapshot? get snapshot => _snapshot;

  /// The row the account holds; null until the first read finishes.
  RiderRequestState? get state => _snapshot?.state;

  /// The read failed, so the screen shows the error state and a retry.
  bool get failed => _failed;

  /// A request is in flight.
  bool get sending => _sending;

  /// A cancel is in flight.
  bool get cancelling => _cancelling;

  /// Any write is in flight: the screen keeps every button off until the
  /// server has answered.
  bool get busy => _sending || _cancelling || _redeeming;

  /// The server refused the last write, with one of its `rider:<code>` answers.
  /// Null when it failed for a reason that is not the write itself.
  RiderRequestRefusalCode? get refusal => _refusal;

  /// True once after a write failed; the screen says one sentence and calls
  /// [clearFailure].
  bool get hasFailure => _sendFailed || _refusal != null;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  void clearFailure() {
    _sendFailed = false;
    _refusal = null;
  }

  /// The code the person has typed. It is not trimmed here: the server strips
  /// spaces and dashes (0204), and the field only checks that something is
  /// there before it turns its button on.
  String get code => _code;

  /// A code redemption is in flight.
  bool get redeeming => _redeeming;

  /// This build can redeem a code at all, which is what draws the field.
  bool get canUseCode => _codes != null;

  /// The code button is on only with something typed and nothing else in
  /// flight, and only on a build that can redeem at all.
  bool get canRedeem => canUseCode && _code.trim().isNotEmpty && !busy;

  /// Typing clears the last refusal: the line is about the code that was sent,
  /// not about the one being fixed.
  void setCode(String value) {
    if (value == _code) return;
    _code = value;
    clearFailure();
    _emit();
  }

  /// Redeems the typed code. Nothing happens while another write is in flight,
  /// and nothing on a build with no backend.
  Future<void> redeem() async {
    final codes = _codes;
    final code = _code.trim();
    if (codes == null || busy || code.isEmpty) return;
    _redeeming = true;
    clearFailure();
    _emit();
    try {
      final state = await codes.redeem(code);
      _snapshot = RiderRequestSnapshot(state: state, phone: _snapshot?.phone);
      // an accepted code is done: the field is emptied and the screen shows the
      // approved row the read below brings back
      if (state == RiderRequestState.approved) _code = '';
      await _reread();
    } on RiderRequestRefusal catch (e) {
      _refusal = e.code;
      await _afterRefusal(e.code);
    } on Object {
      _sendFailed = true;
    }
    _redeeming = false;
    _emit();
  }

  Future<void> load() async {
    _failed = false;
    _emit();
    try {
      _snapshot = await _repository.read();
    } on Object {
      _failed = true;
    }
    _emit();
  }

  /// Asks for driver mode. Does nothing while a write is in flight, and nothing
  /// for an account that cannot ask: an approved rider, or one with no phone
  /// number for Ali to ring.
  Future<void> send() async {
    final snapshot = _snapshot;
    if (busy || snapshot == null || !snapshot.canSend) return;
    _sending = true;
    clearFailure();
    _emit();
    try {
      final state = await _repository.request();
      // the answer, then the row itself for the sent date; a read that fails
      // leaves the date out rather than inventing one from the device clock
      _snapshot = RiderRequestSnapshot(state: state, phone: snapshot.phone);
      await _reread();
    } on RiderRequestRefusal catch (e) {
      _refusal = e.code;
      await _afterRefusal(e.code);
    } on Object {
      _sendFailed = true;
    }
    _sending = false;
    _emit();
  }

  /// Takes a pending request back. The row is gone on the server, so the screen
  /// shows no row at once and then reads what the server holds.
  Future<void> cancel() async {
    if (busy) return;
    final generation = _snapshot?.generation;
    if (generation == null) {
      // nothing names the application this screen shows, so cancelling would be
      // a guess: read the row again instead
      _refusal = RiderRequestRefusalCode.requestChanged;
      await _reread();
      _emit();
      return;
    }
    _cancelling = true;
    clearFailure();
    _emit();
    try {
      await _repository.cancel(generation: generation);
      _snapshot = RiderRequestSnapshot(
        state: RiderRequestState.none,
        phone: _snapshot?.phone,
      );
      await _reread();
    } on RiderRequestRefusal catch (e) {
      _refusal = e.code;
      await _afterRefusal(e.code);
    } on Object {
      _sendFailed = true;
    }
    _cancelling = false;
    _emit();
  }

  Future<void> _reread() async {
    try {
      _snapshot = await _repository.read();
    } on Object {
      // the state the write answered is the state; only the dates are missing
    }
  }

  /// The server knows the row better than this screen does. An account that is
  /// already a rider is shown as one; anything else is read again, so a refusal
  /// caused by a change on the server shows the row it changed to.
  Future<void> _afterRefusal(RiderRequestRefusalCode code) async {
    if (code == RiderRequestRefusalCode.alreadyARider) {
      _snapshot = RiderRequestSnapshot(
        state: RiderRequestState.approved,
        phone: _snapshot?.phone,
      );
      return;
    }
    await _reread();
  }
}
