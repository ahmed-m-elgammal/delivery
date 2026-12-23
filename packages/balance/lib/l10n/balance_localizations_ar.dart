// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'balance_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class BalanceLocalizationsAr extends BalanceLocalizations {
  BalanceLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get balanceTitle => 'رصيدي';

  @override
  String get balanceSubtitle => 'فلوس اترجعتلك من أوردرات دفعتها';

  @override
  String get balanceEmptyTitle => 'مفيش فلوس في رصيدك لسه';

  @override
  String get balanceEmptyBody =>
      'لو أوردر دفعته اتلغى أو اترفض، الفلوس بتيجي هنا.';

  @override
  String get balanceLoadError => 'مش قادرين نقرا رصيدك';

  @override
  String get balanceRetry => 'جرّب تاني';

  @override
  String get withdrawButton => 'حوّلها على فودافون كاش';

  @override
  String get withdrawPromise => 'بتوصل في 24 لـ 48 ساعة';

  @override
  String get withdrawTitle => 'حوّلها على فودافون كاش';

  @override
  String get withdrawAmountLabel => 'المبلغ';

  @override
  String get withdrawNumberLabel => 'رقم فودافون كاش';

  @override
  String get withdrawNumberHint => '11 رقم، الرقم اللي الفلوس هتروح عليه';

  @override
  String get withdrawBadAmount => 'اكتب المبلغ بأرقام، زي 45 أو 45.50';

  @override
  String get entryWithdrawalOnItsWay => 'في الطريق لمحفظتك';

  @override
  String get withdrawSubmit => 'ابعت الطلب';

  @override
  String get withdrawCancel => 'إلغاء';

  @override
  String withdrawWholeBalance(Object amount) {
    return 'كل الرصيد ($amount)';
  }

  @override
  String get withdrawDone => 'الطلب اتبعت. الفلوس بتوصلك في 24 لـ 48 ساعة.';

  @override
  String get withdrawFailed => 'مش قادرين نبعت الطلب';

  @override
  String get withdrawTooMuch => 'ده أكتر من رصيدك';

  @override
  String get withdrawBadNumber => 'ده مش رقم محفظة';

  @override
  String get pendingTitle => 'طلبك في الطريق';

  @override
  String pendingBody(Object amount, Object date, Object number) {
    return '$amount على $number، طلبته $date';
  }

  @override
  String entryRefundOrder(Object code) {
    return 'استرداد أوردر $code';
  }

  @override
  String get entryRefundMessage => 'استرداد تحويل';

  @override
  String entryOrderPayment(Object code) {
    return 'دفعت أوردر $code';
  }

  @override
  String get entryWithdrawalRequested => 'حوّلت الفلوس على محفظتك';

  @override
  String get entryWithdrawalCancelled => 'طلب مش اتبعت ورجع تاني للرصيد';

  @override
  String get entryAdminCredit => 'اتضافت من ماركتك';

  @override
  String get profileRowTitle => 'رصيدي';

  @override
  String profileRowSubtitle(Object amount) {
    return '$amount تصرفها أو ترجعها';
  }

  @override
  String get currencyLabel => 'ج.م';

  @override
  String get balanceStale => 'يمكن ده مش محدث. اسحب لتحت لتحديثه.';

  @override
  String moneyAmount(String amount, String currency) {
    return '$amount $currency';
  }
}
