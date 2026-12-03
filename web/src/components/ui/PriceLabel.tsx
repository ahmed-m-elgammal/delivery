'use client';

// The one place money is composed for display: amount formatted from integer
// piasters, then the localized currency label (AGENTS.md rule 2).
import { useI18n } from '@/i18n';
import { formatAmountFromPiasters } from '@/lib/format';

export function PriceLabel({ piasters }: { piasters: number }) {
  const { locale, t } = useI18n();
  return (
    <span dir={locale === 'ar' ? 'rtl' : 'ltr'}>
      {formatAmountFromPiasters(piasters, locale)} {t('common.egp')}
    </span>
  );
}
