import 'package:flutter/foundation.dart';

import '../domain/balance_repository.dart';
import '../domain/balance_statement.dart';
import '../testing/in_memory_balance_repository.dart' show BalanceFailure;

/// The balance screen's state. The view renders this and forwards taps; every
/// rule about money lives on the server, so this holds answers, not arithmetic.
class BalanceViewModel extends ChangeNotifier {
  BalanceViewModel({required BalanceRepository repository})
    : _repository = repository;

  final BalanceRepository _repository;

  BalanceStatement? _statement;
  BalanceWithdrawal? _open;
  bool _loading = true;
  bool _failed = false;
  bool _requesting = false;
  WithdrawalFailure? _requestFailure;
  bool _disposed = false;

  BalanceStatement? get statement => _statement;

  /// The request he is waiting on, if any: the screen draws it above the rows,
  /// because "where is my money" is the question he opened the screen to ask.
  BalanceWithdrawal? get openWithdrawal => _open;

  bool get loading => _loading;
  bool get failed => _failed;
  bool get requesting => _requesting;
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
      _statement = await _repository.fetch();
      final withdrawals = await _repository.withdrawals();
      _open = withdrawals.where((w) => w.isOpen).firstOrNull;
    } on Object {
      _failed = true;
    }
    _loading = false;
    _emit();
  }

  /// Asks for [amountPiasters] to be sent to [number]. Answers true when the
  /// request landed, so the sheet can close and the screen can say so.
  Future<bool> request(int amountPiasters, String number) async {
    if (_requesting) return false;
    _requesting = true;
    _requestFailure = null;
    _emit();
    try {
      _statement = await _repository.requestWithdrawal(
        amountPiasters: amountPiasters,
        number: number,
      );
      final withdrawals = await _repository.withdrawals();
      _open = withdrawals.where((w) => w.isOpen).firstOrNull;
      _requesting = false;
      _emit();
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
