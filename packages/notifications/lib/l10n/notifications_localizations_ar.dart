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
  String get riderPushPromptTitle => 'خليك عارف الشغل اللي معاك';

  @override
  String get riderPushPromptBody =>
      'هنقولك لما تيجي لك شنطة تانية على نفس الطلب.';

  @override
  String get pushPromptTitle => 'خليك عارف حالة طلبك';

  @override
  String get pushPromptBody => 'هنقولك لما طلبك يتقبل ويبقى في الطريق ويوصل.';

  @override
  String get pushPromptAllow => 'فعّل الإشعارات';

  @override
  String get pushPromptLater => 'مش دلوقتي';
}
