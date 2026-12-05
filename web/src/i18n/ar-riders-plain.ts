// Plain-language layer for the riders list (ar).
export const arRidersPlain: Record<string, string> = {
  'admin.plain.riders.summaryTitle': 'وضعك النهاردة',
  // Same sentence as the plural form: Arabic agreement here is unchanged, so
  // this key exists only to satisfy the parity check, not to say anything new.
  'admin.plain.riders.leadOne':
    'عندك {total} مندوب: {approved} مقبولين، و{requested} مستنيين ردك، و{stopped} مش بيوصّلوا.',
  'admin.plain.riders.lead':
    'عندك {total} مندوب: {approved} مقبولين، و{requested} مستنيين ردك، و{stopped} مش بيوصّلوا.',
  'admin.plain.riders.leadNone': 'مفيش مناديب على الصفحة دي دلوقتي.',
  'admin.plain.riders.means':
    'المندوب مايوصّلش غير لما يكون مقبول. الطلب بيستنى لحد ما توافق عليه، والسحب بيرجّع التوصيل منه.',
  'admin.plain.riders.tileApproved': 'مقبولين',
  'admin.plain.riders.tileApprovedHint': 'يقدروا يوصّلوا',
  'admin.plain.riders.tileRequested': 'مستنيين ردك',
  'admin.plain.riders.tileRequestedHint': 'طلبوا يوصّلوا ومحتاجين ردك',
  'admin.plain.riders.tileStopped': 'مش بيوصّلوا',
  'admin.plain.riders.tileStoppedHint': 'مرفوضين أو اتسحب منهم التوصيل',
  'admin.plain.riders.oweTitle': 'اللي عليهم فلوس',
  'admin.plain.riders.oweEmpty': 'مفيش حد في القائمة عليه فلوس.',
  'admin.plain.riders.hint.requested': 'طلب يوصّل ومستني ردك.',
  'admin.plain.riders.hint.rejected': 'مااتقبلش يوصّل.',
  'admin.plain.riders.hint.revoked': 'اتسحب منه التوصيل.',
  'admin.plain.riders.hint.online': 'مقبول وفاتح دلوقتي.',
  'admin.plain.riders.hint.offline': 'مقبول بس قافل دلوقتي.',
};
