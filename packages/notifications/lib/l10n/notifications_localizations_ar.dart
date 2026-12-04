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
  String get pushStatusPlaced => 'طلبك وصلنا';

  @override
  String get pushStatusAccepted => 'طلبك اتقبل';

  @override
  String get pushStatusPreparing => 'طلبك بيتحضّر';

  @override
  String get pushStatusReady => 'طلبك جاهز';

  @override
  String get pushStatusPickedUp => 'الطيار استلم طلبك';

  @override
  String get pushStatusOnTheWay => 'طلبك في الطريق';

  @override
  String get pushStatusDelivered => 'طلبك اتسلم';

  @override
  String get pushStatusCancelled => 'طلبك اتلغى';

  @override
  String get pushStatusRejected => 'المحل مقدرش يقبل طلبك';

  @override
  String get pushStatusReadyForPickup => 'طلبك جاهز للاستلام';

  @override
  String get pushStatusCollected => 'تم استلام طلبك';

  @override
  String get pushStatusUpdated => 'فيه جديد في طلبك';

  @override
  String get pushPromptTitle => 'خليك عارف حالة طلبك';

  @override
  String get pushPromptBody => 'هنقولك لما طلبك يتقبل ويبقى في الطريق ويوصل.';

  @override
  String get pushPromptAllow => 'فعّل الإشعارات';

  @override
  String get pushPromptLater => 'مش دلوقتي';
}
