// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'rider_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class RiderLocalizationsAr extends RiderLocalizations {
  RiderLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get riderRequestCooldown => 'تقدر تطلب تاني بعد يوم من رد الفريق';

  @override
  String get riderRequestCodeLabel => 'كود الدخول';

  @override
  String get riderRequestCodeSection => 'معاك كود؟';

  @override
  String get riderRequestCodeSubmit => 'استخدم الكود';

  @override
  String get riderRequestCodeUnusable => 'الكود مش شغال. راجعه مع الفريق.';

  @override
  String get riderRequestNotEligible => 'وضع الطيار متقفل. كلّم الدعم يرجّعوه';

  @override
  String get riderRequestRejectedCode =>
      'طلبك اترفض، والكود مش هيغيّر ده. اطلب تاني أو كلّم الفريق.';

  @override
  String get riderRequestRefresh => 'اتأكد تاني';

  @override
  String get riderAccountEntry => 'حسابي';

  @override
  String get riderAccountLoadError => 'مقدرناش نحمّل حسابك. جرّب تاني';

  @override
  String get riderActionDelivered => 'سلّمت الطلب';

  @override
  String get riderActionOnTheWay => 'أنا في الطريق';

  @override
  String get riderActionPickedUp => 'استلمت من الفرع';

  @override
  String riderAmountEgp(String amount) {
    return '$amount جنيه';
  }

  @override
  String get riderAccessOff => 'وضع الطيار اتقفل';

  @override
  String get riderBackAction => 'رجوع';

  @override
  String get riderCallBranch => 'كلّم الفرع';

  @override
  String get riderCallCustomer => 'كلّم العميل';

  @override
  String get riderCallSupport => 'كلّم الدعم';

  @override
  String get riderCancel => 'إلغاء';

  @override
  String get riderCashToCollect => 'هتلم من العميل';

  @override
  String get riderCheckingAccount => 'بنتأكد من حسابك…';

  @override
  String get riderConfirm => 'تأكيد';

  @override
  String get riderCustomerSection => 'سلّم لـ';

  @override
  String get riderDeleteBlockCash =>
      'لو معاك فلوس من التوصيل، سلّمها قبل ما نقفل حسابك';

  @override
  String get riderDeleteBlockOrder => 'لو عندك طلب شغّال، خلّصه الأول';

  @override
  String get riderDeleteBlockTeam =>
      'طلبك بيروح للفريق، وحسابك بيفضل شغّال لحد ما يأكدوا';

  @override
  String get riderDeleteNo => 'لأ، سيبني';

  @override
  String get riderDeleteRow => 'طلب حذف الحساب';

  @override
  String get riderDeleteRowSent => 'طلب الحذف اتبعت';

  @override
  String get riderDeleteSend => 'ابعت الطلب';

  @override
  String get riderDeleteSentNoPhone => 'الطلب اتبعت. هنتواصل معاك';

  @override
  String riderDeleteSentPhone(String phone) {
    return 'الطلب اتبعت. هنكلّمك على $phone';
  }

  @override
  String get riderDeleteTitle => 'طلب حذف الحساب';

  @override
  String riderDeliveredConfirmBody(String amount) {
    return 'متأكد إنك سلّمت الطلب وخدت $amount؟ مش هينفع ترجع في الخطوة دي.';
  }

  @override
  String riderDeliveredConfirmBodyFeeOpen(String food, String fee) {
    return 'متأكد إنك سلّمت الطلب وخدت $food تمن الأكل؟ خد كمان رسوم التوصيل $fee، إلا لو اتلمت على الطلب ده. مش هينفع ترجع في الخطوة دي.';
  }

  @override
  String get riderDeliveredConfirmTitle => 'سلّمت الطلب؟';

  @override
  String riderDeliveryFee(String amount) {
    return 'رسوم التوصيل للشركة $amount';
  }

  @override
  String get riderDeliveryFeeCollected =>
      'رسوم التوصيل اتلمت خلاص على الطلب ده.';

  @override
  String get riderDeliveryFeeNote => 'مش من فلوسك، وبتتلم مرة واحدة للطلب.';

  @override
  String get riderDirections => 'الاتجاهات';

  @override
  String riderMoneySince(String day) {
    return 'من $day';
  }

  @override
  String get riderMoneyToday => 'النهارده';

  @override
  String get riderMoneyTodaySoFar => 'النهارده لحد دلوقتي';

  @override
  String get riderDoneColCollected => 'حصّلت';

  @override
  String get riderDoneColEarned => 'كسبت';

  @override
  String get riderDoneColOwes => 'عليك';

  @override
  String get riderDoneCurrency => 'جنيه';

  @override
  String get riderDoneEmpty => 'لسه مفيش حركات';

  @override
  String get riderDoneError => 'مقدرناش نحمّل. جرّب تاني';

  @override
  String get riderDoneMoreFailed => 'معرفناش نحمّل الحركات الأقدم.';

  @override
  String get riderDoneNetSupport => 'اتصل بالدعم';

  @override
  String get riderDoneOlder => 'شوف أقدم';

  @override
  String get riderDoneRetry => 'جرّب تاني';

  @override
  String get riderDoneRowCollected => 'اتحصّل';

  @override
  String get riderDoneRowEarning => 'اتحسب ليك';

  @override
  String get riderDoneRowOther => 'حركة تانية';

  @override
  String get riderDoneRowPayout => 'استلمت من الشركة';

  @override
  String get riderDoneRowSettlement => 'سلّمت';

  @override
  String get riderDoneSignOwe => 'عليك للشركة';

  @override
  String get riderDoneSignOwed => 'الشركة عليها ليك';

  @override
  String get riderDoneSignZero => 'حسابك متساوي';

  @override
  String get riderDoneTabDone => 'فلوسي';

  @override
  String get riderDoneTabHistory => 'السجل';

  @override
  String get riderDoneTabNow => 'الطلبات';

  @override
  String get riderDoneTitle => 'الفلوس';

  @override
  String riderDoneWhen(String day, String time) {
    return '$day الساعة $time';
  }

  @override
  String riderDoorFlat(String flat) {
    return 'شقة $flat';
  }

  @override
  String riderDoorFloor(String floor) {
    return 'دور $floor';
  }

  @override
  String riderDoorLandmark(String landmark) {
    return 'علامة مميزة: $landmark';
  }

  @override
  String get riderDoorNote => 'ملاحظة العميل';

  @override
  String get riderDropAction => 'مش هقدر آخده';

  @override
  String get riderDropBody =>
      'هيرجع للطلبات المتاحة عشان طيار تاني ياخده. بعد ما تستلم الأكل مش هينفع ترجّعه، كلّم الدعم.';

  @override
  String get riderDropCallSupport => 'كلّم الدعم عشان ترجّع الطلب.';

  @override
  String get riderDropConfirm => 'آه، رجّعه';

  @override
  String get riderDropStay => 'لأ، هكمّل';

  @override
  String get riderDropTitle => 'ترجّع الطلب؟';

  @override
  String riderDurationAnd(String first, String second) {
    return '$first و$second';
  }

  @override
  String riderDurationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ساعة',
      many: '$count ساعة',
      few: '$count ساعات',
      two: 'ساعتين',
      one: 'ساعة',
    );
    return '$_temp0';
  }

  @override
  String riderDurationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count دقيقة',
      many: '$count دقيقة',
      few: '$count دقايق',
      two: 'دقيقتين',
      one: 'دقيقة',
    );
    return '$_temp0';
  }

  @override
  String riderFeeWithFirst(String amount) {
    return 'رسوم التوصيل للشركة $amount بتتلم مع أول جزء يتسلّم.';
  }

  @override
  String get riderFindAddress => 'دوّر على العنوان';

  @override
  String get riderLocationDenied =>
      'الموقع مقفول، فالطلبات مش هتترتب حسب الأقرب. شغّله من إعدادات الموبايل';

  @override
  String get riderLocationOpenSettings => 'افتح الإعدادات';

  @override
  String get riderLocationSharing => 'بنبعت موقعك';

  @override
  String get riderLocationSharingOpen => 'بنبعت موقعك والتطبيق مفتوح';

  @override
  String get riderLocationSheetBody =>
      'وإنت شغّال والتطبيق مفتوح، بنبعت موقعك للفريق. كده القائمة بتحط أقرب الطلبات الأول، والفريق بيعرف مين بره. بيقف لما تقفل الشغل. وتقدر تغيّره في أي وقت من إعدادات الموبايل';

  @override
  String get riderLocationSheetContinue => 'متابعة';

  @override
  String get riderLocationSheetTitle => 'شارك موقعك وإنت شغّال';

  @override
  String get riderNoPinCall =>
      'العنوان ده من غير نقطة على الخريطة. اتصل بالعميل لما توصل.';

  @override
  String get riderFoodCash => 'كاش الأكل';

  @override
  String riderFoodLine(Object amount) {
    return 'الأكل $amount';
  }

  @override
  String get riderGoOffline => 'اقفل الشغل';

  @override
  String get riderHelpAction => 'كلّم الدعم';

  @override
  String get riderHistoryEmpty => 'لسه مخلّصتش حاجة';

  @override
  String get riderHistoryTitle => 'السجل';

  @override
  String get riderHomeEmptyMessage => 'لما ماركتك تسندلك طلب، هيظهر هنا.';

  @override
  String get riderHomeEmptyTitle => 'مفيش طلبات عليك';

  @override
  String get riderHomeTitle => 'الطلبات';

  @override
  String riderItemLine(String quantity, String name) {
    return '$quantity × $name';
  }

  @override
  String get riderItemsSection => 'الأصناف';

  @override
  String riderItemWeightGrams(String value) {
    return '$value جم';
  }

  @override
  String riderItemWeightKilograms(String value) {
    return '$value كجم';
  }

  @override
  String riderJobPickups(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count استلام',
      many: '$count استلامًا',
      few: '$count استلامات',
      two: 'استلامين',
      one: 'استلام واحد',
    );
    return '$_temp0';
  }

  @override
  String riderJobPickupsAgo(String pickups, String ago) {
    return '$pickups · $ago';
  }

  @override
  String riderScheduledFor(String time) {
    return 'مجدول الساعة $time';
  }

  @override
  String get riderLanguageArabic => 'العربية';

  @override
  String get riderLanguageEnglish => 'English';

  @override
  String get riderLanguageSection => 'اللغة';

  @override
  String get riderLoadError => 'معرفناش نحمّل طلباتك.';

  @override
  String get riderLogOut => 'اخرج من الحساب';

  @override
  String get riderLogOutBlocked => 'عندك طلب شغّال. خلّصه الأول';

  @override
  String get riderLogOutBody => 'مش هتستلم طلبات';

  @override
  String get riderLogOutConfirm => 'اخرج';

  @override
  String get riderLogOutStay => 'ابقى';

  @override
  String get riderLogOutTitle => 'تخرج من الحساب؟';

  @override
  String get riderModeHint => 'افتح تطبيق الطيار';

  @override
  String get riderModeLabel => 'وضع الطيار';

  @override
  String get riderNotARiderAction => 'اخرج من الحساب';

  @override
  String get riderNotARiderContact => 'كلّم الدعم';

  @override
  String get riderNotARiderMessage => 'اطلب من الفريق يرجعوه';

  @override
  String get riderNotificationsBlockedHint =>
      'الإشعارات مقفولة من إعدادات الموبايل';

  @override
  String get riderNotificationsHint => 'هنقولك لما يحصل جديد في طلب معاك';

  @override
  String get riderNotificationsLabel => 'إشعارات الطلبات';

  @override
  String get riderNotificationsSection => 'الإشعارات';

  @override
  String get riderOffline => 'مش شغّال';

  @override
  String get riderOfflineBody =>
      'مش هتستلم طلبات جديدة، وهنبطل ناخد موقعك كمان';

  @override
  String get riderOfflineTitle => 'تبقى مش شغّال؟';

  @override
  String get riderOk => 'ماشي';

  @override
  String get riderOnline => 'شغّال';

  @override
  String get riderOrderNote => 'ملاحظة الطلب';

  @override
  String riderOrderNumber(String number) {
    return 'الطلب $number';
  }

  @override
  String get riderPoolAtCap =>
      'خلّص التوصيل الحالي الأول. تقدر تاخد طلب تاني بعده.';

  @override
  String get riderPoolCash => 'هتستلم';

  @override
  String get riderPoolClaim => 'خد الطلب ده';

  @override
  String get riderPoolClaiming => 'بيتاخد الطلب...';

  @override
  String riderPoolDistance(int metres) {
    return 'على بعد $metres متر';
  }

  @override
  String riderPoolDistanceKm(String km) {
    return 'على بعد $km كم';
  }

  @override
  String get riderPoolEmpty =>
      'مفيش طلبات متاحة دلوقتي. الطلبات الجديدة هتظهر هنا.';

  @override
  String get riderPoolFailed => 'مقدرناش ناخد الطلب. جرّب تاني.';

  @override
  String riderPoolFeeIncluded(String amount) {
    return 'منها $amount رسوم توصيل للشركة';
  }

  @override
  String riderPoolItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صنف',
      many: '$count صنفًا',
      few: '$count أصناف',
      two: 'صنفين',
      one: 'صنف واحد',
    );
    return '$_temp0';
  }

  @override
  String get riderPoolNoPrep => 'مفيش حاجة تتحضّر، استلم على طول';

  @override
  String get riderPoolOffline => 'ابدأ وردية عشان تشوف الطلبات المتاحة';

  @override
  String riderPoolOpen(int count) {
    return '$count طلب متاح';
  }

  @override
  String get riderPoolTaken => 'مندوب تاني خد الطلب ده.';

  @override
  String get riderPoolTitle => 'الطلبات المتاحة';

  @override
  String get riderPoolVendorRider =>
      'طلبات المطعم بتاعتك بتيجي عن طريق المطعم، مش من القائمة دي.';

  @override
  String get riderPresenceUnknown => 'معرفناش نعرف حالتك. دوس عشان تجرّب تاني';

  @override
  String get riderProfileTitle => 'حسابي';

  @override
  String riderReadyAgo(String duration) {
    return 'جاهز بقاله $duration';
  }

  @override
  String get riderReadyJustNow => 'جاهز دلوقتي';

  @override
  String get riderReadyUnknown => 'مش عارفين وقت الجاهزية';

  @override
  String get riderRefusedActivePart =>
      'مش هينفع تخرج أوفلاين وعندك طلب مش خلصان.';

  @override
  String get riderRefusedCashUnsettled => 'معاك فلوس من التوصيل. سلّمها الأول';

  @override
  String get riderRefusedDeleteActivePart =>
      'مش هينفع تطلب حذف الحساب وعندك طلب مش خلصان.';

  @override
  String get riderRefusedNoRiderRow => 'حسابك لسه مش متفعّل كطيار.';

  @override
  String get riderRefusedNoRiderRowSupport =>
      'حسابك لسه مش متفعّل كطيار. كلّم الدعم';

  @override
  String get riderReportAction => 'في مشكلة؟';

  @override
  String get riderReportBody => 'اختار اللي حصل، وهنبعت للدعم مع الطلب.';

  @override
  String get riderReportTitle => 'في إيه؟';

  @override
  String get riderRequestAddPhone => 'ضيف رقمك';

  @override
  String get riderRequestAskAgain => 'اطلب تاني';

  @override
  String get riderRequestBulletCash => 'بتلم الكاش من العميل وبتسلّمه';

  @override
  String get riderRequestBulletPick =>
      'إنت اللي بتختار الطلبات من القائمة المتاحة';

  @override
  String get riderRequestBulletShift =>
      'بتفتح وردية لما تكون جاهز، وبتخلّصها لما تحب';

  @override
  String get riderRequestCancel => 'الغي الطلب';

  @override
  String get riderRequestCancelBody => 'تقدر تبعته تاني في أي وقت';

  @override
  String get riderRequestCancelTitle => 'تلغي الطلب؟';

  @override
  String riderRequestDecidedOn(String date) {
    return 'اتقرر $date';
  }

  @override
  String get riderRequestLoadError => 'مقدرناش نحمّل طلبك';

  @override
  String get riderRequestLoadErrorHint => 'اتأكد من النت وجرّب تاني.';

  @override
  String get riderRequestNotApproved => 'ما اتوافقش على طلبك المرة دي';

  @override
  String get riderRequestPendingBody =>
      'الفريق بيراجع كل طلب. هنقولك أول ما يقرروا';

  @override
  String get riderRequestPendingTitle => 'طلبك عند الفريق';

  @override
  String get riderRequestPhoneNeeded => 'محتاجين رقم تليفون نكلمك عليه';

  @override
  String get riderRequestRejectedBody => 'لو الظروف اتغيرت، تقدر تطلب تاني';

  @override
  String get riderRequestRejectedTitle => 'طلبك ما اتوافقش عليه';

  @override
  String get riderRequestRevokedBody =>
      'الفريق بس اللي يقدر يرجّعه. كلّم الدعم';

  @override
  String get riderRequestRowHint => 'وصّل طلبات في مدينتك';

  @override
  String get riderRequestRowTitle => 'وصّل مع ماركتك';

  @override
  String get riderRequestSend => 'ابعت الطلب';

  @override
  String get riderRequestSendFailed => 'ما اتبعتش. جرّب تاني';

  @override
  String riderRequestSentOn(String date) {
    return 'اتبعت $date';
  }

  @override
  String get riderRequestSentWaiting => 'الطلب اتبعت، مستني المراجعة';

  @override
  String get riderRetry => 'جرّب تاني';

  @override
  String get riderSectionAccount => 'الحساب';

  @override
  String get riderSectionSupport => 'الدعم';

  @override
  String get riderShiftAlreadyOpen => 'انت في وردية بالفعل';

  @override
  String get riderShiftCollected => 'حصّلت';

  @override
  String get riderShiftDeliveries => 'توصيلات';

  @override
  String get riderShiftEarned => 'كسبت';

  @override
  String get riderShiftEnd => 'خلّص الوردية';

  @override
  String get riderShiftEndActivePart =>
      'مش هتقدر تخلّص الوردية وفي أوردر لسه مخلصش.';

  @override
  String riderShiftEndBody(String cash) {
    return 'حصّلت $cash كاش في الوردية دي. سلّمها لما الفريق يحاسبك';
  }

  @override
  String get riderShiftEndTitle => 'تخلّص الوردية؟';

  @override
  String riderShiftEndedAt(String time) {
    return 'الوردية خلصت $time';
  }

  @override
  String riderShiftEndedCash(String cash) {
    return 'الوردية خلصت. حصّلت $cash';
  }

  @override
  String get riderShiftError => 'معرفناش نجيب الوردية. جرّب تاني';

  @override
  String get riderShiftNotOn => 'مش في وردية';

  @override
  String get riderShiftNotOpen => 'انت مش في وردية';

  @override
  String get riderShiftNotYours => 'الوردية دي مش بتاعتك';

  @override
  String get riderShiftOpenMoney => 'افتح فلوسي';

  @override
  String riderShiftPaidOut(String cash) {
    return 'اتسوّى. ماركتك دفعتلك $cash';
  }

  @override
  String riderShiftRange(String start, String duration) {
    return '$start لحد دلوقتي، $duration';
  }

  @override
  String riderShiftSettled(String cash) {
    return 'اتسوّى. سلّمت $cash';
  }

  @override
  String riderShiftSince(String time) {
    return 'في وردية من $time';
  }

  @override
  String get riderShiftStart => 'ابدأ وردية';

  @override
  String get riderShiftStay => 'لأ، كمّل';

  @override
  String get riderShiftTitle => 'الوردية دي';

  @override
  String get riderShopAsCustomer => 'اطلب كعميل';

  @override
  String get riderSignOut => 'اخرج من الحساب';

  @override
  String get riderSignedOutAction => 'ادخل بحسابك';

  @override
  String get riderSignedOutMessage => 'سجّل الدخول تاني عشان تشوف طلباتك.';

  @override
  String get riderSignedOutTitle => 'إنت مسجّل خروج';

  @override
  String get riderStaleNotice =>
      'معرفناش نحدّث. الأوقات اللي تحت ممكن تكون قديمة.';

  @override
  String get riderStatusAccepted => 'اتقبل، تقدر تستلمه';

  @override
  String get riderStatusCancelled => 'اتلغى';

  @override
  String get riderStatusDelivered => 'اتسلّم';

  @override
  String get riderStatusOnTheWay => 'في الطريق';

  @override
  String get riderStatusOther => 'في التنفيذ';

  @override
  String get riderStatusPickedUp => 'استلمته';

  @override
  String get riderStatusReady => 'جاهز تستلمه';

  @override
  String get riderStatusRejected => 'مرفوض';

  @override
  String get riderStayOnline => 'لأ، خليك شغّال';

  @override
  String get riderStepDelivered => 'سلّمت';

  @override
  String get riderStepFailed => 'معرفناش نحفظ الخطوة دي. جرّب تاني.';

  @override
  String get riderStepNotYours => 'الطلب ده مش عليك خلاص.';

  @override
  String get riderStepPickedUp => 'استلمت';

  @override
  String get riderStepToRestaurant => 'للمطعم';

  @override
  String get riderStepWrong => 'الطلب ده اتغيّر خلاص. ارجع حدّث القائمة.';

  @override
  String get riderSwipeDelivered => 'اسحب عشان تأكد التسليم';

  @override
  String get riderSwipeOnTheWay => 'اسحب: أنا في الطريق';

  @override
  String get riderSwipePickedUp => 'اسحب عشان تأكد الاستلام';

  @override
  String get riderTakeBreak => 'آه، ارتاح';

  @override
  String get riderTryAgain => 'جرّب تاني';

  @override
  String get riderUnfinishedHidden =>
      'في طلب عليك مش ظاهر في القايمة. كلّم الدعم';

  @override
  String get riderUnfinishedHiddenNoSupport =>
      'في طلب عليك مش ظاهر في القايمة.';

  @override
  String get riderVendorSection => 'استلم من';

  @override
  String riderVersion(String version) {
    return 'الإصدار $version';
  }

  @override
  String get riderWhatsapp => 'واتساب';

  @override
  String get riderWriteFailed => 'ما اتغيّرش. جرّب تاني';

  @override
  String get riderRefuseAction => 'العميل رفض الطلب';

  @override
  String get riderRefuseTitle => 'العميل رفض ليه؟';

  @override
  String get riderRefuseBody =>
      'ده بينهي الطلب للشنطة دي وبيتسجل على العميل. مش هيتحسب عليك.';

  @override
  String get riderRefuseConfirmTitle => 'تسجّل إن العميل رفض؟';

  @override
  String riderRefuseConfirmBody(String reason) {
    return 'السبب: $reason. الطلب بيخلص هنا، وتقدر تقفل الشيفت أو تاخد اللي بعده. مش هينفع ترجع فيه.';
  }

  @override
  String get riderRefuseKeep => 'مش دلوقتي';

  @override
  String get riderRefuseConfirm => 'أيوه، سجّلها';

  @override
  String get riderRefuseAlreadyRecorded => 'في رفض متسجل على الطلب ده خلاص.';

  @override
  String get riderRefuseNotAllowed => 'السبب ده مش بيتسجل من هنا.';

  @override
  String get riderStatusRefused => 'مرفوض';

  @override
  String get riderRefuseWrongItem => 'صنف غلط';

  @override
  String get riderRefuseMissingItem => 'فيه صنف ناقص';

  @override
  String get riderRefuseDamaged => 'الأكل تالف';

  @override
  String get riderRefuseColdOrNotAsDescribed => 'بارد أو مش زي الوصف';

  @override
  String get riderRefuseLatePastPromise => 'متأخر عن الميعاد';

  @override
  String get riderRefuseChangedMind => 'العميل غيّر رأيه';

  @override
  String get riderRefuseNoAnswer => 'محدش رد على الباب';

  @override
  String get riderRefuseWrongAddress => 'العنوان غلط';

  @override
  String get riderRefuseRiderNeverArrived => 'أنا مجتش';

  @override
  String get riderMapSection => 'على الخريطة';

  @override
  String get riderMapPickupPin => 'الاستلام';

  @override
  String get riderMapDropPin => 'التسليم';

  @override
  String get riderMapNoPickup =>
      'الفرع ملوش نقطة على الخريطة، فالخريطة مش هتقدر تعرض الطرفين. عنوانه تحت لسه بيفتح في تطبيق الخرايط.';

  @override
  String get riderMapNoDrop =>
      'العميل ملوش نقطة على الخريطة، فالخريطة مش هتقدر تعرض الطرفين. العنوان تحت لسه بيفتح في تطبيق الخرايط.';

  @override
  String get riderMapNoPoints =>
      'مفيش نقطة على الخريطة لأي من الطرفين، فمفيش حاجة تتعرض على الخريطة. العناوين تحت لسه بتفتح في تطبيق الخرايط.';

  @override
  String get riderMapUncovered => 'الخريطة مش مغطية المكانين دول.';

  @override
  String get riderMapUncoveredHint =>
      'العناوين تحت لسه بتفتح في تطبيق الخرايط.';

  @override
  String get riderMapFailed => 'الخريطة ما اتحمّلتش.';

  @override
  String get riderMapFailedDetail => 'غالبًا المشكلة في الاتصال.';

  @override
  String get riderMapRetry => 'جرّب تاني';
}
