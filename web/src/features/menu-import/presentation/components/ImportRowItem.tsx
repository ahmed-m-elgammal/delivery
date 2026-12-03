'use client';

import { Pill } from '@/components/ui/Pill';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { formatCount } from '@/lib/format';
import { useI18n } from '@/i18n';
import type { ImportErrorCode, ImportRowResult } from '../../domain/importRows';
import styles from './import.module.css';

/** One checked sheet row: the item when it is fine, the problems when it is not. */
export function ImportRowItem({ row }: { row: ImportRowResult }) {
  const { t, locale } = useI18n();
  const item = row.item;
  const failed = row.errors.length > 0;
  const name = item ? (locale === 'ar' ? item.nameAr || item.nameEn : item.nameEn || item.nameAr) : '';
  return (
    <div className={`${styles.row} ${failed ? styles.rowError : ''}`}>
      <span className={styles.line}>{formatCount(row.line, locale)}</span>
      <div className={styles.rowText}>
        {item ? (
          <span className={styles.rowName}>{name}</span>
        ) : (
          // each cell is its own isolated chip, so the cells keep the sheet's order in Arabic too
          <span className={styles.cells}>
            {row.cells.map((cell, index) =>
              cell === '' ? null : (
                <bdi key={index} className={styles.cell}>
                  {cell}
                </bdi>
              ),
            )}
          </span>
        )}
        {item ? <span className={styles.rowMeta}>{item.category}</span> : null}
        {failed ? (
          <div className={styles.rowPills}>
            {row.errors.map((code: ImportErrorCode) => (
              <Pill key={code} tone="error">
                {t(`import.error.${code}`)}
              </Pill>
            ))}
          </div>
        ) : null}
      </div>
      {item ? (
        <>
          <span className={styles.rowPrice}>
            <PriceLabel piasters={item.pricePiasters} />
          </span>
          {item.available ? null : <Pill tone="warning">{t('menu.out')}</Pill>}
        </>
      ) : null}
    </div>
  );
}
