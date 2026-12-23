// Arabic copy for the Wallets tab. Mirrors en-wallets.ts (AGENTS.md rule 2).
// الأرقام والحدود نفسها مش هنا: بتيجي من جدول الإعدادات، والشاشة بتقول "مش متظبط"
// بدل ما تطبع قيمة افتراضية موجودة في الكود.
export const arWallets: Record<string, string> = {
  'admin.nav.wallets': 'المحافظ',
  'admin.wallets.title': 'المحافظ',
  'admin.wallets.subtitle': 'الأرقام اللي العملاء بيدفعوا عليها، والحد بتاع كل رقم، واللي وصل عليها.',
  'admin.wallets.switchOff':
    'العملاء لسه مش شايفين فودافون كاش في الدفع. لحد ما تشغّلها من تحت، كل طلب هيتدفع كاش عند الاستلام؛ والرسايل اللي بتوصل بتتسجل برضه.',

  'admin.wallets.numbers.title': 'الأرقام',
  'admin.wallets.numbers.hint':
    'بتتحفظ كإعدادات، فالدفع والموبايل والشاشة دي كلهم بيقروا نفس السطر. مفيش حاجة هنا مكتوبة في الكود.',

  'admin.wallets.limits.title': 'الحدود',
  'admin.wallets.limits.hint':
    'لما الرقم يوصل حده بيتوقف عرضه، والعملاء بيدفعوا كاش عند الاستلام لحد ما يتصفّر.',
  'admin.wallets.limits.note':
    'كل رقم ليه حده وليه يومه وشهره، بيتحسبوا بتوقيت القاهرة. تنزيل الحد مش بيلغي دفعة في الطريق: أول قراءة دفع بعد كده بتشوف الرقم الجديد.',

  'admin.wallets.f.wallet_payment_number.label': 'الرقم اللي العملاء بيدفعوا عليه',
  'admin.wallets.f.wallet_payment_number.hint': 'بيظهر في الدفع. الموبايل بيراقب الرقم ده عشان رسايل التحويل.',
  'admin.wallets.f.wallet_payment_ussd_template.label': 'الكود اللي الموبايل بيطلبه',
  'admin.wallets.f.wallet_payment_ussd_template.hint':
    'كود USSD اللي ورا زرار الدفع: المبلغ ورقم المحفظة بيتحطوا مكان الفراغين في الكود. لازم يكون فيه الاتنين، وإلا الموبايل هيطلب مبلغ غلط أو رقم غلط.',
  'admin.wallets.f.wallet_overflow_number.label': 'الرقم التاني',
  'admin.wallets.f.wallet_overflow_number.hint':
    'بيتعرض لما الرقم الأول يخلص لليوم. سيبه فاضي لو مفيش شريحة تانية.',
  'admin.wallets.f.wallet_customer_payments_enabled.label': 'العملاء يقدروا يدفعوا بالمحفظة',
  'admin.wallets.f.wallet_customer_payments_enabled.hint':
    'مقفول يعني كاش عند الاستلام بس. السجل بيفضل يسجل الرسايل في الحالتين.',
  'admin.wallets.f.wallet_daily_cap.label': 'أقصى اللي الرقم الواحد يستقبله في اليوم',
  'admin.wallets.f.wallet_daily_cap.hint': 'بيتحسب لكل رقم، من نص الليل لنص الليل بتوقيت القاهرة.',
  'admin.wallets.f.wallet_monthly_cap.label': 'أقصى اللي الرقم الواحد يستقبله في الشهر',
  'admin.wallets.f.wallet_monthly_cap.hint': 'بيتحسب لكل رقم، من أول الشهر بتوقيت القاهرة.',

  'admin.wallets.bounds': 'المسموح: من {min} لـ {max} جنيه',
  'admin.wallets.notSet': 'مش متظبط',
  'admin.wallets.on': 'مفتوح',
  'admin.wallets.off': 'مقفول',
  'admin.wallets.none': '—',
  'admin.wallets.ruleMissing': 'ده مش بيتعدل من هنا: قاعدته ناقصة من قاعدة البيانات.',
  'admin.wallets.save': 'احفظ',
  'admin.wallets.saving': 'بيتحفظ…',
  'admin.wallets.saved': 'اتحفظ',
  'admin.wallets.discard': 'الغِ',

  'admin.wallets.error.title': 'المحافظ مش مقروءة',
  'admin.wallets.error.hint': 'الشاشة مش عارفة توصل للإعدادات. جرّب تاني.',
  'admin.wallets.error.required': 'ده مينفعش يبقى فاضي.',
  'admin.wallets.error.invalid': 'ده مش رقم.',
  'admin.wallets.error.range': 'برة المسموح: من {min} لـ {max}.',

  'admin.wallets.fail.forbidden': 'الأرقام دي للمسؤول بس.',
  'admin.wallets.fail.invalid_value': 'السيرفر رفض {label}. راجعه وجرّب تاني.',
  'admin.wallets.fail.unknown_setting': 'السيرفر مش عارف {label}.',
  'admin.wallets.fail.nothing_to_save': 'مفيش حاجة اتغيرت.',
  'admin.wallets.fail.failed': 'متحفظش. جرّب تاني.',

  'admin.wallets.usage.title': 'الحد واقف فين',
  'admin.wallets.usage.hint': 'اللي كل رقم خده النهاردة والشهر ده من حده، والفاضل كام.',
  'admin.wallets.usage.unavailable': 'الأرقام اللحظية مش مقروءة دلوقتي. اللي فوق لسه بيتحفظ عادي.',
  'admin.wallets.usage.col.slot': 'أنهي',
  'admin.wallets.usage.col.number': 'الرقم',
  'admin.wallets.usage.col.today': 'النهاردة',
  'admin.wallets.usage.col.leftToday': 'فاضل النهاردة',
  'admin.wallets.usage.col.month': 'الشهر ده',
  'admin.wallets.usage.col.leftMonth': 'فاضل الشهر ده',
  'admin.wallets.usage.col.state': 'الحالة',
  'admin.wallets.usage.slot.main': 'الأساسي',
  'admin.wallets.usage.slot.overflow': 'التاني',
  'admin.wallets.usage.state.accepting': 'بيستقبل',
  'admin.wallets.usage.state.fullDay': 'خلص النهاردة',
  'admin.wallets.usage.state.fullMonth': 'خلص الشهر',
  'admin.wallets.usage.notSetHint': 'مفيش رقم لسه، فمش بيتعرض على العملاء.',

  // سجل التغييرات في شاشة الإعدادات بيسمّي المفتاح من هنا، فتغيير المحفظة يبان
  // هناك باسمه مش باسم المفتاح.
  'admin.settings.s.wallet_payment_number.label': 'رقم المحفظة اللي العملاء بيدفعوا عليه',
  'admin.settings.s.wallet_payment_ussd_template.label': 'كود USSD اللي الموبايل بيطلبه',
  'admin.settings.s.wallet_overflow_number.label': 'رقم المحفظة التاني',
  'admin.settings.s.wallet_customer_payments_enabled.label': 'العملاء يقدروا يدفعوا بالمحفظة',
  'admin.settings.s.wallet_daily_cap.label': 'الحد اليومي للمحفظة',
  'admin.settings.s.wallet_monthly_cap.label': 'الحد الشهري للمحفظة',
};
