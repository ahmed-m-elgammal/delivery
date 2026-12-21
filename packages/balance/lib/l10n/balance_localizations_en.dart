// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'balance_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class BalanceLocalizationsEn extends BalanceLocalizations {
  BalanceLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get balanceTitle => 'My balance';

  @override
  String get balanceSubtitle =>
      'Money refunded to you from orders you paid for';

  @override
  String get balanceEmptyTitle => 'Nothing in your balance yet';

  @override
  String get balanceEmptyBody =>
      'When an order you paid for is cancelled or refused, the money comes here.';

  @override
  String get balanceLoadError => 'Could not read your balance';

  @override
  String get balanceRetry => 'Try again';

  @override
  String get withdrawButton => 'Send it to my Vodafone Cash';

  @override
  String get withdrawPromise => 'Arrives in 24 to 48 hours';

  @override
  String get withdrawTitle => 'Send it to your Vodafone Cash';

  @override
  String get withdrawAmountLabel => 'Amount';

  @override
  String get withdrawNumberLabel => 'Vodafone Cash number';

  @override
  String get withdrawNumberHint => '11 digits, the number the money goes to';

  @override
  String get withdrawBadAmount =>
      'Type the amount in numbers, like 45 or 45.50';

  @override
  String get entryWithdrawalOnItsWay => 'On its way to your wallet';

  @override
  String get withdrawSubmit => 'Send the request';

  @override
  String get withdrawCancel => 'Cancel';

  @override
  String withdrawWholeBalance(Object amount) {
    return 'All of it ($amount)';
  }

  @override
  String get withdrawDone =>
      'Request sent. The money arrives in 24 to 48 hours.';

  @override
  String get withdrawFailed => 'Could not send the request';

  @override
  String get withdrawTooMuch => 'That is more than your balance';

  @override
  String get withdrawBadNumber => 'That is not a wallet number';

  @override
  String get pendingTitle => 'Your request is on its way';

  @override
  String pendingBody(Object amount, Object date, Object number) {
    return '$amount to $number, asked $date';
  }

  @override
  String entryRefundOrder(Object code) {
    return 'Refund for order $code';
  }

  @override
  String get entryRefundMessage => 'Refund of a transfer';

  @override
  String entryOrderPayment(Object code) {
    return 'Paid for order $code';
  }

  @override
  String get entryWithdrawalRequested => 'Sent back to your wallet';

  @override
  String get entryWithdrawalCancelled =>
      'A request that could not be sent came back';

  @override
  String get entryAdminCredit => 'Added by Marketak';

  @override
  String get profileRowTitle => 'My balance';

  @override
  String profileRowSubtitle(Object amount) {
    return '$amount to spend or take back';
  }

  @override
  String get currencyLabel => 'EGP';

  @override
  String moneyAmount(String amount, String currency) {
    return '$amount $currency';
  }

  @override
  String get balanceStale => 'This may be out of date. Pull down to refresh.';
}
