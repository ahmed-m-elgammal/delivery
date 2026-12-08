'use client';

import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import type { DiscountType } from '../../domain/promos';

/** How a code takes money off, in one place, so both promo lists say it alike. */
export function PromoDiscount({
  discountType,
  value,
}: {
  discountType: DiscountType;
  value: number | null;
}) {
  const { t, locale } = useI18n();
  if (discountType === 'free_delivery' || value === null) {
    return <>{t('adminPromos.type.free_delivery')}</>;
  }
  if (discountType === 'fixed') return <PriceLabel piasters={value} />;
  return <>{`${formatCount(value, locale)}%`}</>;
}
