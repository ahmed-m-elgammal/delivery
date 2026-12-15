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
    'الدعوة أُرسلت، لكن الصلاحية لم تُمنح: هذا الحساب لم يُستخدم بعد. اطلب منه تسجيل الدخول مرة، ثم أعد الدعوة.',
  'admin.admins.failure.grantFailed': 'الدعوة أُرسلت لكن الصلاحية لم تُمنح. حاول مرة أخرى.',
  'admin.admins.failure.failed': 'حدث خطأ. حاول مرة أخرى.',
  'admin.admins.failure.rateLimited': 'خدمة البريد الخاصة بالمشروع رفضت الإرسال: تسمح بدعوتين في الساعة. لم تُمنح أي صلاحية. حاول بعد قليل، أو استخدم بريدًا له حساب بالفعل.',
  'admin.admins.failure.addressNotAuthorized': 'خدمة البريد الخاصة بالمشروع لا توصّل إلى هذا البريد إطلاقًا. حتى تُضبط لترسل لأي عنوان، لا يمكن دعوة إلا عناوين فريق المشروع.',
  'admin.admins.confirmNeverUsedNoDate': 'هذا الحساب لم يُستخدم قط. هذا ليس حسابًا لهذا البريد بعد.',
  'admin.admins.failure.neverSignedIn': 'هذا الحساب لم يُستخدم قط. اطلب منه تسجيل الدخول مرة، ثم أعد الدعوة.',
  'admin.admins.confirmNeverUsed': 'أُنشئ في {date} ولم يسجّل الدخول قط. هذا ليس حسابًا استُخدم من قبل.',
  'admin.admins.confirmCreated': 'أُنشئ في {date}.',
  'admin.admins.notInThisBuild': 'دعوة المشرفين غير مفعّلة في هذا البناء.',
  'admin.admins.notInThisBuildHint': 'شاشة الدعوة تحتاج نشر الدالة الخاصة بها على هذا المشروع.',
  'admin.admins.failure.sessionExpired': 'انتهت الجلسة. سجّل الدخول من جديد ثم أرسل الدعوة.',
  'admin.admins.failure.changed': 'البريد والحساب لم يعودا متطابقين. ابدأ من جديد.',
  'admin.admins.refusedTitle': 'هذه الشاشة للمشرفين.',
  'admin.admins.refusedHint': 'الحساب الذي سجّلت به ليس مشرفًا. سجّل بحساب مشرف.',
  'admin.admins.pending': 'الدعوة معلّقة',
  'admin.admins.confirmTitle': 'هذا البريد له حساب بالفعل',
  'admin.admins.confirmBody': '{name} لديه حساب بالفعل ({email}). نجعله مشرفًا؟',
  'admin.admins.confirmAlreadyAdmin': '{name} مشرف بالفعل ({email}). نمنحه الصلاحية مرة أخرى؟',
  'admin.admins.confirmAction': 'نعم، اجعله مشرفًا',
  'admin.admins.confirmCancel': 'لا، اتركه',
  'admin.admins.alreadyAdmin': '{email} كان مشرفًا بالفعل. لم يتغير شيء.',
};
