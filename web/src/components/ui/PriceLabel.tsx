'use client';

// The shared money widget: amount from integer piasters and the localized
// unit, composed here from the formatter so no screen builds its own money
// string (AGENTS.md rule 2).
import { useI18n } from '@/i18n';
import { formatAmountFromPiasters } from '@/lib/format';

export function PriceLabel({ piasters }: { piasters: number }) {
  const { locale, t } = useI18n();
  // The figure is its own left-to-right run. In Arabic a bare "-75" inside an
  // rtl run puts the minus on the wrong side of the digits, so the sign and the
  // digits are isolated and the unit stays in the surrounding flow.
  return (
    <span dir={locale === 'ar' ? 'rtl' : 'ltr'}>
      <bdi dir="ltr">{formatAmountFromPiasters(piasters, locale)}</bdi> {t('common.egp')}
    </span>
  );
}
