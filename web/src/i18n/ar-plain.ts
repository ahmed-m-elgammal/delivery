// Plain-language layer for the admin screens (ar).
export const arPlain: Record<string, string> = {
  'admin.plain.whatMeans': 'معنى ذلك',

  'admin.plain.promo.lead':
    'العروض كلفتك {cost} في هذه الفترة، و{rate} من العملاء الذين استخدموها أعادوا الطلب.',
  'admin.plain.promo.leadNoRate':
    'العروض كلفتك {cost} في هذه الفترة، ولا توجد بيانات كافية بعد لمعرفة كم منهم عاد للطلب.',
  'admin.plain.promo.one': 'العرض {code} هو الوحيد هنا، و{rate} من عملائه أعادوا الطلب.',
  'admin.plain.promo.bestWorst':
    'الأفضل في إعادة العملاء: {best} ({bestRate}). والأضعف: {worst} ({worstRate}).',
  'admin.plain.promo.means': 'المال الذي دفعته خصومات، وهل عاد من استخدمها ليطلب مرة أخرى.',

  'admin.plain.margin.lead': 'مبيعات المتاجر في هذه الفترة {sales}، وأكبر ثلاثة متاجر تحقق {share} منها.',
  'admin.plain.margin.leadNoShare': 'مبيعات المتاجر في هذه الفترة {sales}.',
  'admin.plain.margin.one':
    '{best} هو المتجر الوحيد الذي باع في هذه الفترة، بمبيعات {bestSales}، وتحتفظ لنفسك بـ{bestKeep} منها.',
  'admin.plain.margin.bestWorst':
    '{best} يبيع أكثر من غيره ({bestSales}) وتحتفظ لنفسك بـ{bestKeep} منه. {worst} يبيع أقل من غيره ({worstSales}).',
  'admin.plain.margin.means':
    'كم باع كل متجر، وكم يتبقى لك أن تدفع له، وكم يبقى لك بعد الخصومات التي تحملتها.',

  'admin.plain.trend.lead': 'وصلتك {orders} طلبًا من {customers} عميلًا، و{newCount} منهم عملاء جدد.',
  'admin.plain.trend.means': 'من طلب، وكم منهم كان جديدًا، وهل عاد الناس لطلب ثانٍ.',
};
