// The password an admin resets on a shop's owner login, in Arabic. Its own file
// so ar-vendor-login.ts stays about making a login, not about changing one.
export const arVendorReset: Record<string, string> = {
  'admin.vendors.reset.action': 'إعادة تعيين كلمة مرور المالك',
  'admin.vendors.reset.hint':
    'حدّد كلمة مرور جديدة للحساب اللي المحل شغّال عليه. مفيش أي حاجة تانية في المحل بتتغير.',
  'admin.vendors.reset.warning':
    'كلمة المرور اللي المحل بيدخل بيها دلوقتي بتقف عن الشغل أول ما تحدّد الجديدة. أي حد مسجّل دخول بالفعل بيفضل داخل لحد ما يخرج.',
  'admin.vendors.reset.confirm': 'حدّد كلمة المرور الجديدة',
  'admin.vendors.reset.doneTitle': 'كلمة المرور الجديدة اتحددت',
  'admin.vendors.reset.doneBody':
    'الحساب اللي تحت بيدخل بكلمة المرور دي من دلوقتي. مفيش أي بريد اتبعت لحد.',
  'admin.vendors.reset.doneNoEmail':
    'كلمة المرور الجديدة لحساب المحل تحت. مفيش أي بريد اتبعت لحد.',
  'admin.vendors.reset.shownOnce':
    'انسخ كلمة المرور دلوقتي: اللوحة دي آخر مكان بتظهر فيه، ومش متخزنة في أي مكان.',
  'admin.vendors.reset.notInternal':
    'الحساب ده على بريد حقيقي، مش على marketak.internal. اتعامل معاه كحساب شخص.',
  'admin.vendors.reset.failure.readFailed':
    'مقدرناش نقرأ الحساب، فلسه مش عارفين هو إيه. مفيش أي حاجة اتغيرت.',
  'admin.vendors.reset.failure.notAllowed': 'إعادة تعيين كلمة المرور تحتاج حساب مشرف معتمد.',
  'admin.vendors.reset.failure.sessionExpired': 'الجلسة خلصت. سجّل الدخول تاني وبعدين جرّب.',
  'admin.vendors.reset.failure.noOwnerLogin':
    'المحل ده ملوش حساب مالك لسه. اعمل حسابه الأول وبعدين غيّر كلمة المرور.',
  'admin.vendors.reset.failure.loginGone':
    'حساب المالك مش موجود في Authentication. اعمل للمحل حساب جديد.',
  'admin.vendors.reset.failure.noVendor': 'المحل مش موجود. حدّث الشاشة.',
  'admin.vendors.reset.failure.badPassword':
    'كلمة المرور لازم تكون بين ١٢ و٧٢ حرف، فيها حروف وأرقام ومن غير مسافات.',
  'admin.vendors.reset.failure.auditFailed':
    'كلمة المرور اتغيرت، بس سجل التدقيق مسجّلهاش. جرّب تاني عشان تتسجل.',
  'admin.vendors.reset.failure.notDeployed':
    'دالة كلمة المرور لسه مش على المشروع ده. مفيش حاجة اتغيرت.',
  'admin.vendors.reset.failure.failed': 'كلمة المرور ماتغيرتش. جرّب تاني.',
};
