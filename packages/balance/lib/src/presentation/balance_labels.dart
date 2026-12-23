import 'package:core/core.dart';

import '../../l10n/balance_localizations.dart';
import '../domain/balance_statement.dart';

/// The words for a row's reason. One place, so every surface that shows a
/// movement says the same thing about the same code.
String balanceReasonText(
  BalanceLocalizations l10n,
  BalanceEntry entry, {
  bool sent = false,
}) =>
    switch (entry.reason) {
      BalanceReason.refundOrder => l10n.entryRefundOrder(entry.orderCode ?? ''),
      BalanceReason.refundMessage => l10n.entryRefundMessage,
      BalanceReason.orderPayment => l10n.entryOrderPayment(entry.orderCode ?? ''),
      // the money left the balance the moment he asked; it reaches his wallet
      // only when the admin marks it sent, and the row says which of the two
      // is true right now
      BalanceReason.withdrawalRequested =>
        sent ? l10n.entryWithdrawalRequested : l10n.entryWithdrawalOnItsWay,
      BalanceReason.withdrawalCancelled => l10n.entryWithdrawalCancelled,
      BalanceReason.adminCredit => l10n.entryAdminCredit,
      BalanceReason.unknown => '',
    };

/// The amount as a row reads it: a credit with a plus, a debit with a minus,
/// both through the one shared money formatter.
String balanceAmountText(
  BalanceLocalizations l10n,
  BalanceEntry entry,
  String language,
) {
  final formatted =
      AppNumberFormat.egpFromPiasters(entry.amountPiasters.abs(), language);
  final signed = entry.amountPiasters < 0 ? '-$formatted' : '+$formatted';
  return l10n.moneyAmount(signed, l10n.currencyLabel);
}
