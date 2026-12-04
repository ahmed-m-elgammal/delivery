'use client';

import { Pill } from '@/components/ui/Pill';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { formatCount } from '@/lib/format';
import { useI18n } from '@/i18n';
import type { ImportProduct } from '../../domain/importRows';
import styles from './import.module.css';

/**
 * One item of the checked sheet. An item with sizes shows one chip per size
 * (label and price) instead of one line per size row; a plain item shows its
 * price like before.
 */
export function ImportProductItem({ product }: { product: ImportProduct }) {
  const { t, locale } = useI18n();
  const name =
    locale === 'ar' ? product.nameAr || product.nameEn : product.nameEn || product.nameAr;
  const first = product.variants[0];
  const sized = product.variants.some((variant) => variant.size !== '');
  return (
    <div className={styles.row}>
      <span className={styles.line}>{formatCount(first?.line ?? 0, locale)}</span>
      <div className={styles.rowText}>
        <span className={styles.rowName}>{name}</span>
        <span className={styles.rowMeta}>{product.category}</span>
        {sized ? (
          <div className={styles.rowPills}>
            {product.variants.map((variant) => (
              <span key={variant.line} className={styles.sizeChip}>
                <bdi>{variant.size}</bdi>
                <PriceLabel piasters={variant.pricePiasters} />
                {variant.available ? null : <Pill tone="warning">{t('menu.out')}</Pill>}
              </span>
            ))}
          </div>
        ) : null}
      </div>
      {sized || !first ? null : (
        <>
          <span className={styles.rowPrice}>
            <PriceLabel piasters={first.pricePiasters} />
          </span>
          {first.available ? null : <Pill tone="warning">{t('menu.out')}</Pill>}
        </>
      )}
    </div>
  );
}
