import 'balance_statement.dart';

/// A refusal from the balance seam, carrying the code the screen renders.
class BalanceFailure implements Exception {
  const BalanceFailure(this.reason);

  final WithdrawalFailure reason;
}

/// The server's own refusal, as the one thing that is wrong. It raises codes
/// (`withdrawal:not_a_wallet`, `withdrawal:over_the_balance`), never prose, so
/// the screen says the specific line instead of "try again" - which is what a
/// customer does with the same wrong number.
WithdrawalFailure withdrawalFailureFor(String message) {
  if (message.contains('withdrawal:not_a_wallet')) return WithdrawalFailure.badNumber;
  if (message.contains('withdrawal:over_the_balance')) return WithdrawalFailure.tooMuch;
  return WithdrawalFailure.failed;
}
