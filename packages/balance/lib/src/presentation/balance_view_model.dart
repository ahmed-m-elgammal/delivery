import 'package:flutter/foundation.dart';

import '../domain/balance_repository.dart';
import '../domain/balance_statement.dart';
import '../domain/balance_failure.dart';
import '../domain/wallet_number.dart';

/// The balance screen's state. The view renders this and forwards taps; every
/// rule about money lives on the server, so this holds answers, not arithmetic.
class BalanceViewModel extends ChangeNotifier {
  BalanceViewModel({required BalanceRepository repository})
    : _repository = repository;

  final BalanceRepository _repository;

  BalanceStatement? _statement;
  BalanceWithdrawal? _open;
  Set<String> _sent = const {};
  bool _loading = true;
  bool _failed = false;
  bool _requesting = false;
  bool _stale = false;
  WithdrawalFailure? _requestFailure;
  bool _disposed = false;

  BalanceStatement? get statement => _statement;

  /// The request he is waiting on, if any: the screen draws it above the rows,
  /// because "where is my money" is the question he opened the screen to ask.
  BalanceWithdrawal? get openWithdrawal => _open;

  /// True when the admin has marked this withdrawal sent: the same row then
  /// stops saying "on its way" and says where the money got to.
  bool withdrawalSent(String? id) => id != null && _sent.contains(id);

  bool get loading => _loading;
  bool get failed => _failed;
  bool get requesting => _requesting;

  /// True when the rows on screen may be out of date: a re-read failed, but the
  /// money itself is where the last answer said it is. The screen says so
  /// instead of pretending the request failed.
  bool get stale => _stale;
  WithdrawalFailure? get requestFailure => _requestFailure;

  int get balancePiasters => _statement?.balancePiasters ?? 0;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  void clearRequestFailure() {
    _requestFailure = null;
    _emit();
  }

  Future<void> load() async {
    _failed = false;
    _emit();
    try {
      await _read();
      _stale = false;
    } on Object {
      _failed = true;
    }
    _loading = false;
    _emit();
  }

  Future<void> _read() async {
    _statement = await _repository.fetch();
    final withdrawals = await _repository.withdrawals();
    _open = withdrawals.where((w) => w.isOpen).firstOrNull;
    _sent = {
      for (final w in withdrawals)
        if (w.status == 'sent') w.id,
    };
  }

  /// A re-read that does not throw: the screen keeps what it has and says it may
  /// be behind, which is the truth after a request that already landed.
  Future<void> refresh() async {
    try {
      await _read();
      _stale = false;
    } on Object {
      _stale = true;
    }
    _emit();
  }

  /// Asks for [amountPiasters] to be sent to [number]. Answers true when the
  /// request landed, so the sheet can close and the screen can say so.
  Future<bool> request(int amountPiasters, String number) async {
    if (_requesting) return false;
    // the shape is checked here, before the request leaves the phone: the
    // server refuses the same shape with the same code (0305), and a customer
    // who typed ten digits should not wait for a round trip to hear it
    final wallet = walletNumberOf(number);
    if (wallet == null) {
      _requestFailure = WithdrawalFailure.badNumber;
      _emit();
      return false;
    }
    _requesting = true;
    _requestFailure = null;
    _emit();
    try {
      // the request's own answer, not a second read: the money has already left
      // the balance, and a re-read that failed would say the opposite
      final done = await _repository.requestWithdrawal(
        amountPiasters: amountPiasters,
        number: wallet,
      );
      _statement = BalanceStatement(
        balancePiasters: done.balancePiasters,
        rows: _statement?.rows ?? const [],
      );
      _open = BalanceWithdrawal(
        id: done.id,
        amountPiasters: done.amountPiasters,
        destination: done.destination,
        status: 'requested',
        requestedAt: done.requestedAt,
      );
      _requesting = false;
      _emit();
      // then the list, quietly: a failure here leaves the screen saying it may
      // be behind, never saying the request did not happen
      await refresh();
      return true;
    } on BalanceFailure catch (failure) {
      _requestFailure = failure.reason;
    } on Object {
      _requestFailure = WithdrawalFailure.failed;
    }
    _requesting = false;
    _emit();
    return false;
  }
}
