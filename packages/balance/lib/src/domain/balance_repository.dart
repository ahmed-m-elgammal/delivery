import 'balance_statement.dart';

/// The balance seam: one read of the statement, the request to send it back,
/// and the requests already made. The backend answers codes and piasters; the
/// screen owns every word.
abstract class BalanceRepository {
  /// The balance and its rows, newest first.
  Future<BalanceStatement> fetch();

  /// Ask for [amountPiasters] to be sent to [number]. Answers the statement
  /// after the request, so the screen redraws from the answer alone.
  Future<BalanceStatement> requestWithdrawal({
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
