// نصوص تسجيل الرفض (ar)؛ بتتضم مع نصوص الأدمن في index.tsx.
export const arRefusal: Record<string, string> = {
  'admin.orders.refusal.menu': 'العميل رفض الطلب',
  'admin.orders.refusal.title': 'تسجّل إن العميل رفض الطلب ده؟',
  'admin.orders.refusal.hint': 'الطلب هيتلغي والحسابات هتتسجّل. وبيتحسب على العميل في علامة الرفض. مش هينفع ترجّعه.',
  'admin.orders.refusal.part': 'أنهي جزء من التاجر',
  'admin.orders.refusal.noneYet':
    'مفيش جزء من الطلب ده عند الباب لسه. الرفض بيتسجّل والمندوب عند الباب: اتسلّم للمندوب أو في الطريق، أو جاهز للاستلام في طلب الاستلام.',
  'admin.orders.refusal.reason': 'السبب',
  'admin.orders.refusal.count': '{used} من {max}',
  'admin.orders.refusal.confirm': 'أيوه، سجّل الرفض',
  'admin.orders.refusal.keep': 'مش دلوقتي',
  'admin.orders.refusal.note': 'ملاحظة للسجل (للأدمن بس)',
  'admin.orders.refusal.failure.noReason': 'اختار السبب الأول.',
  'admin.orders.refusal.failure.wrongStep':
    'الرفض بيتسجّل والمندوب عند الباب: اتسلّم للمندوب أو في الطريق، أو جاهز للاستلام في طلب الاستلام.',
  'admin.orders.refusal.failure.reasonNotAllowed': 'السبب ده مش من الأسباب اللي الأدمن بيسجّلها.',
  'admin.orders.refusal.failure.held': 'الطلب ده موقوف على مكالمة تأكيد. افك الوقف الأول.',
  'admin.orders.refusal.failure.unknownReason': 'السبب ده مش موجود.',
  'admin.orders.refusal.failure.tooLong': 'السبب طويل. خليه أقل من 200 حرف.',
  'admin.orders.refusal.failure.partNotFound': 'الجزء ده من الطلب مش موجود. حدّث القائمة.',
  'admin.orders.refusal.failure.alreadyRecorded': 'الرفض متسجّل خلاص على الجزء ده.',
  'admin.orders.refusal.failure.closed': 'الجزء ده اتقفل خلاص، مينفعش يترفض.',
  'admin.orders.refusal.failure.notAllowed': 'الأدمن بس يقدر يسجّل رفض.',
  'admin.orders.refusal.failure.unavailable': 'العملية ماتمتش. جرّب تاني.',
};
