// Plain-language layer for the admin screens (ar).
export const arPlain: Record<string, string> = {
  'admin.plain.whatMeans': 'يعني إيه',

  'admin.plain.promo.lead':
    'العروض كلفتك {cost} في الفترة دي، و{rate} من العملاء اللي استخدموها طلبوا تاني.',
  'admin.plain.promo.leadNoRate':
    'العروض كلفتك {cost} في الفترة دي، ولسه مفيش بيانات كفاية نعرف منها كام منهم طلبوا تاني.',
  'admin.plain.promo.one': 'العرض {code} هو الوحيد هنا، و{rate} من عملائه طلبوا تاني.',
  'admin.plain.promo.bestWorst':
    'أحسن واحد في رجوع العملاء: {best} ({bestRate}). وأضعف واحد: {worst} ({worstRate}).',
  'admin.plain.promo.means': 'الفلوس اللي دفعتها خصومات، وهل اللي استخدمها رجع طلب تاني.',

  'admin.plain.margin.lead': 'مبيعات المتاجر في الفترة دي {sales}، وأكبر تلات متاجر بيعملوا {share} منها.',
  'admin.plain.margin.leadNoShare': 'مبيعات المتاجر في الفترة دي {sales}.',
  'admin.plain.margin.one':
    '{best} هو المتجر الوحيد اللي باع في الفترة دي، بمبيعات {bestSales}، وتحتفظ لنفسك بـ{bestKeep} منها.',
  'admin.plain.margin.bestWorst':
    '{best} بيبيع أكتر من غيره ({bestSales}) وتحتفظ لنفسك بـ{bestKeep} منه. {worst} بيبيع أقل من غيره ({worstSales}).',
  'admin.plain.margin.means':
    'كام باع كل متجر، وكام لسه عليك تدفع له، وكام يفضل لك بعد الخصومات اللي شيلتها.',

  'admin.plain.trend.means': 'مين طلب، وكام منهم كان جديد، وهل الناس رجعوا طلبوا تاني.',
};
