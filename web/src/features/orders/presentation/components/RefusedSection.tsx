'use client';

import { useI18n } from '@/i18n';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { formatClock } from '@/lib/format';
import type { RefusedPart } from '../../domain/types';
import styles from './orders.module.css';

/**
 * Today's refused parts, beside the board (0217).
 *
 * A refused part leaves the live board, so without this a vendor's food would
 * vanish with no word and no payout line. The reason is the CODE the server
 * sends, never the admin's free text - that can carry customer details - and
 * the second line says whether the vendor is paid for the food out of the
 * refusal, which is the only thing the vendor needs from it at launch. There is
 * no dispute action here: nothing for the vendor to tap.
 */
export function RefusedSection({ parts }: { parts: RefusedPart[] }) {
  const { t, locale } = useI18n();
  if (parts.length === 0) return null;
  return (
    <section className={styles.refusedSection} aria-label={t('vendor.refused.title')}>
      <h2 className={styles.refusedTitle}>{t('vendor.refused.title')}</h2>
      <ul className={styles.refusedList}>
        {parts.map((part) => (
          <li key={part.partId} className={styles.refusedRow}>
            <span className={styles.number}>#{part.number}</span>
            <span className={styles.cardMeta}>{formatClock(part.at, locale)}</span>
            <span>{t(`vendor.refused.reason.${part.reasonCode}`)}</span>
            <span className={styles.cardMeta}>
              {part.vendorPaid ? t('vendor.refused.paid') : t('vendor.refused.notPaid')}
            </span>
            <span className={styles.money}>
              <PriceLabel piasters={part.foodPiasters} />
            </span>
          </li>
        ))}
      </ul>
    </section>
  );
}
