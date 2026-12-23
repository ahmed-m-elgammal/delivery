// The login a shop gets when an admin adds it, in Arabic. Its own file so
// ar-admin.ts stays under the line cap.
export const arVendorLogin: Record<string, string> = {
  'admin.vendors.login.hint':
    'المحل بياخد حسابه دلوقتي. العنوان وكلمة المرور تحت: اقرأهم، أو سلّمهم.',
  'admin.vendors.login.addressLabel': 'عنوان الدخول',
  'admin.vendors.login.passwordLabel': 'كلمة المرور',
  'admin.vendors.login.newPassword': 'كلمة مرور جديدة',
  'admin.vendors.login.copy': 'نسخ',
  'admin.vendors.login.copied': 'تم النسخ',
  'admin.vendors.login.takenNote': 'لو العنوان مستخدم لمحل تاني، بيتضاف له رقم.',
  'admin.vendors.login.existingLabel': 'أو اربط حساب موجود بالفعل',
  'admin.vendors.login.existingHint': 'سيبه فاضي لو عايز تعمل حساب جديد للمحل.',
  'admin.vendors.login.existingNote': 'الحساب ده بيتربط كمالك. لا حساب جديد ولا كلمة مرور جديدة.',
  'admin.vendors.login.doneTitle': 'المحل وحسابه جاهزين',
  'admin.vendors.login.doneBody': '{email} بيدخل بكلمة المرور دي. مفيش أي بريد اتبعت لحد.',
  'admin.vendors.login.linkedTitle': 'الحساب الموجود اتربط',
  'admin.vendors.login.linkedBody': '{email} بقى مالك المحل.',
  'admin.vendors.login.draftNote': 'المحل يفضل مسودة لحد ما تشغّله.',
  'admin.vendors.login.shopAddedTitle': 'المحل اتضاف، لكن حسابه لأ',
  'admin.vendors.login.shopAddedBody':
    'المحل مسودة من غير مالك. مفيش حاجة ضاعت: جرّب الحساب تاني من هنا.',
  'admin.vendors.login.retry': 'جرّب الحساب تاني',
  'admin.vendors.login.makeAction': 'اعمل حسابه',
  'admin.vendors.login.close': 'إغلاق',
  'admin.vendors.login.failure.notAllowed': 'عمل حساب لمحل يحتاج حساب مشرف معتمد.',
  'admin.vendors.login.failure.sessionExpired':
    'الجلسة خلصت. سجّل الدخول تاني وبعدين أضف المحل.',
  'admin.vendors.login.failure.badEmail': 'ده مش بريد صحيح.',
  'admin.vendors.login.failure.badPassword':
    'كلمة المرور لازم تكون بين ١٢ و٧٢ حرف، فيها حروف وأرقام ومن غير مسافات.',
  'admin.vendors.login.failure.ownerExists':
    'المحل ده له حساب مالك بالفعل. افتح المحل تشوفه، أو اربط الحساب ده هناك.',
  'admin.vendors.login.failure.noLogin':
    'مفيش حساب بالعنوان ده. راجعه، أو سيب الخانة فاضية واعمل حساب جديد.',
  'admin.vendors.login.failure.noVendor': 'المحل مش موجود. حدّث القائمة وأضفه من جديد.',
  'admin.vendors.login.failure.noAddress':
    'كل العناوين اللي الاسم ده يديها مستخدمة. غيّر الاسم الإنجليزي وجرّب تاني.',
  'admin.vendors.login.failure.createFailed': 'الحساب ماتعملش، والمحل من غير مالك. جرّب تاني.',
  'admin.vendors.login.failure.linkFailed':
    'الحساب اتعمل ومتربطش، فاتشال تاني. مفيش حاجة اتسابت. جرّب تاني.',
  'admin.vendors.login.failure.loginKept':
    'الحساب {email} اتعمل ومتربطش، ومقدرناش نشيله. امسحه من Authentication وجرّب تاني.',
  'admin.vendors.login.failure.notDeployed':
    'دالة الحساب لسه مش على المشروع ده. المحل اتضاف، وحسابه يتعمل بعد ما تتنشر.',
  'admin.vendors.login.failure.failed': 'الحساب مامشيش. المحل اتضاف، جرّب الحساب تاني.',
};
