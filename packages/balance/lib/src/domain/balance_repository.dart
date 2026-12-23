import 'balance_statement.dart';

/// The balance seam: one read of the statement, the request to send it back,
/// and the requests already made. The backend answers codes and piasters; the
/// screen owns every word.
abstract class BalanceRepository {
  /// The balance and its rows, newest first.
  Future<BalanceStatement> fetch();

  /// Ask for [amountPiasters] to be sent to [number]. Answers what the request
  /// itself said, never a second read: the money has left the balance by the
  /// time this returns, and a re-read that fails must not look like a failure
  /// to send.
  Future<WithdrawalRequested> requestWithdrawal({
    required int amountPiasters,
    required String number,
  });

  /// The customer's own requests, open first as the server orders them.
  Future<List<BalanceWithdrawal>> withdrawals();

  /// Just the figure, for the checkout: what he can spend on this order. One
  /// read of the same statement, so the number the checkout offers and the
  /// number the screen shows cannot disagree.
  Future<int> balance();
}
