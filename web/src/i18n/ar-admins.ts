// Arabic copy for the admins screen (/admin/admins/). Mirrors en-admins.ts
// (AGENTS.md rule 2).
export const arAdmins: Record<string, string> = {
  'admin.nav.admins': 'المشرفون',

  'admin.admins.title': 'المشرفون',
  'admin.admins.subtitle':
    'من يستطيع فتح هذه اللوحة. الدعوة تبعث له بريدًا وتمنحه الصلاحية في الحال.',
  'admin.admins.inviteTitle': 'دعوة مشرف',
  'admin.admins.inviteHint':
    'أي بريد ينفع: المشرفون والمحلات فريق عمل، لا عملاء. يصله بريد ليعيّن كلمة المرور.',
  'admin.admins.emailLabel': 'بريده الإلكتروني',
  'admin.admins.emailPlaceholder': 'name@example.com',
  'admin.admins.inviteAction': 'أرسل الدعوة',
  'admin.admins.inviting': 'جارٍ الإرسال…',
  'admin.admins.sent': 'أُرسلت الدعوة إلى {email}، والصلاحية مفعّلة.',
  'admin.admins.sentExisting': '{email} لديه حساب بالفعل، فلا حاجة لدعوة. والصلاحية مفعّلة.',

  'admin.admins.listTitle': 'من هو مشرف',
  'admin.admins.empty': 'لا مشرفين بعد.',
  'admin.admins.emptyHint': 'أول مشرف يُضاف يدويًا، وكل من بعده من هنا.',
  'admin.admins.since': 'مشرف منذ',
  'admin.admins.notDecided': 'لم يُعتمد بعد',
  'admin.admins.noName': 'بلا اسم',
  'admin.admins.error': 'تعذّر تحميل المشرفين.',
  'admin.admins.errorHint': 'تحقق من الاتصال وحاول مرة أخرى.',

  'admin.admins.status.approved': 'معتمد',
  'admin.admins.status.requested': 'قيد الطلب',
  'admin.admins.status.rejected': 'مرفوض',
  'admin.admins.status.revoked': 'مسحوب',

  'admin.admins.failure.badEmail': 'هذا ليس بريدًا صحيحًا.',
  'admin.admins.failure.notAllowed': 'دعوة مشرف تحتاج حساب مشرف معتمد.',
  'admin.admins.failure.inviteFailed': 'لم تُرسل الدعوة ولم يتغير شيء. حاول مرة أخرى.',
  'admin.admins.failure.noLogin':
    'الدعوة أُرسلت، لكن لا ملف شخصي لهذا البريد بعد. اطلب منه تسجيل الدخول مرة، ثم أعد الدعوة.',
  'admin.admins.failure.grantFailed': 'الدعوة أُرسلت لكن الصلاحية لم تُمنح. حاول مرة أخرى.',
  'admin.admins.failure.failed': 'حدث خطأ. حاول مرة أخرى.',
};
