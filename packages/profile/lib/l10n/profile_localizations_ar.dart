// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'profile_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class ProfileLocalizationsAr extends ProfileLocalizations {
  ProfileLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get addressesTitle => 'عناويني';

  @override
  String get addressesEmptyTitle => 'مفيش عناوين محفوظة لسه';

  @override
  String get addressesEmptyHint => 'هتضيف عنوان أول مرة تعمل فيها طلب.';

  @override
  String get addressNoLabel => 'عنوان';

  @override
  String get defaultBadge => 'الأساسي';

  @override
  String get makeDefault => 'استخدمه للطلبات';

  @override
  String get deleteAddress => 'امسح';

  @override
  String get deleteTitle => 'تمسح العنوان ده؟';

  @override
  String get deleteBody => 'الطلبات القديمة بتفضل محتفظة بعنوان التوصيل.';

  @override
  String get cancel => 'إلغاء';

  @override
  String get loadError => 'معرفناش نحمّل عناوينك.';

  @override
  String get actionFailed => 'ما تمتش العملية. جرب تاني.';

  @override
  String get addressWriteSignIn => 'سجّل دخول تاني عشان تعدّل عناوينك.';

  @override
  String get addressWriteConflict =>
      'عنوان تاني بقى الافتراضي في نفس اللحظة. جرّب تاني.';

  @override
  String get addressWriteBlocked =>
      'عنوان من عناوينك مش قادرين نعدّله دلوقتي، فالتغيير ما تمّش. كلّم الدعم وهنظبطه.';

  @override
  String get addressWriteDefaultAfterDelete =>
      'العنوان اتمسح، بس مقدرناش نختار عنوان افتراضي جديد. اختار واحد انت.';

  @override
  String get addressWriteDeleteSignedOut =>
      'العنوان اتمسح. سجّل دخول تاني عشان تختار عنوان افتراضي جديد.';
}
