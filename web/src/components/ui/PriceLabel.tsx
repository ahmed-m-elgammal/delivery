'use client';

// The shared money widget: amount from integer piasters and the localized
// unit, both composed by formatMoney so no screen builds its own (AGENTS.md
// rule 2).
import { useI18n } from '@/i18n';
import { formatMoney } from '@/lib/format';

export function PriceLabel({ piasters }: { piasters: number }) {
  const { locale, t } = useI18n();
  return (
    <span dir={locale === 'ar' ? 'rtl' : 'ltr'}>
      {formatMoney(piasters, locale, t('common.egp'))}
    </span>
  );
}
