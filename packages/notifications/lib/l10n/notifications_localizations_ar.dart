// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'notifications_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class NotificationsLocalizationsAr extends NotificationsLocalizations {
  NotificationsLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get pushTitleOrder => 'طلبك';

  @override
  String get pushTitleBalance => 'رصيدك';

  @override
  String get pushStatusWalletCredit => 'فلوس اتضافت لرصيدك';

  @override
  String get pushStatusWalletReturned =>
      'طلبك مش اتبعت. الفلوس رجعت على رصيدك.';

  @override
  String get pushStatusPlaced => 'وصلنا';

  @override
  String get pushStatusAccepted => 'اتقبل';

  @override
  String get pushStatusPreparing => 'بيتحضّر';

  @override
  String get pushStatusReady => 'جاهز';

  @override
  String get pushStatusPickedUp => 'الطيار استلمه';

  @override
  String get pushStatusOnTheWay => 'في الطريق';

  @override
  String get pushStatusDelivered => 'اتسلم';

  @override
  String get pushStatusCancelled => 'اتلغى';

  @override
  String get pushStatusRejected => 'المحل رفضه';

  @override
  String get pushStatusReadyForPickup => 'جاهز تستلمه';

  @override
  String get pushStatusPartDelivered => 'جزء من الطلب وصل';

  @override
  String get pushStatusCollected => 'اتسلّم من المحل';

  @override
  String get pushStatusUpdated => 'فيه جديد';

  @override
  String get pushStatusRiderSecondBag => 'شنطة تانية جاهزة في نفس الطلب';

  @override
  String get pushStatusRiderAssigned => 'فيه طلب جديد عليك';

  @override
  String get pushStatusRiderReady => 'الأكل جاهز للاستلام';

  @override
  String get riderPushPromptTitle => 'تحديثات الطلب';

  @override
  String get riderPushPromptBody =>
      'ماركتك بيطلب إذن الإشعارات عشان يبلّغك لما تيجي لك شنطة تانية على نفس الطلب. تقدر تغيّر الإذن في أي وقت من إعدادات الموبايل.';

  @override
  String get pushPromptTitle => 'تحديثات الطلب';

  @override
  String get pushPromptBody =>
      'ماركتك بيطلب إذن الإشعارات عشان يبلّغك لما طلبك يتقبل ويبقى في الطريق ويوصل. تقدر تغيّر الإذن في أي وقت من إعدادات الموبايل.';

  @override
  String get pushPromptAllow => 'متابعة';
}
