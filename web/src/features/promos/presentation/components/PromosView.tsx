'use client';

import { Button } from '@/components/ui/Button';
import { Pill } from '@/components/ui/Pill';
import { Toggle } from '@/components/ui/Toggle';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { formatCount } from '@/lib/format';
import { useI18n } from '@/i18n';
import type { PromosState } from '../usePromos';
import styles from './promos.module.css';

export function PromosView({ state }: { state: PromosState }) {
  const { t, locale } = useI18n();

  const offerValue = (promo: PromosState['promos'][number]) =>
    promo.kind === 'percent'
      ? t('promo.percentOff', { value: formatCount(promo.value, locale) })
      : t('promo.fixedOff', { value: formatCount(Math.round(promo.value / 100), locale) });

  return (
    <div className={styles.page}>
      <header className={styles.header}>
        <p className={styles.subtitle}>{t('promo.subtitle')}</p>
      </header>

      <span className={styles.countLine}>
        {t('promo.activeCount', { count: formatCount(state.active, locale) })}
      </span>

      {state.promos.length === 0 ? (
        <div className={styles.list}>
          <div className={styles.empty}>
            <span className={styles.emptyTitle}>{t('promo.emptyTitle')}</span>
            <span>{t('promo.emptyHint')}</span>
          </div>
        </div>
      ) : (
        <div className={styles.list}>
          {state.promos.map((promo) => (
            <div key={promo.id} className={`${styles.row} ${promo.active ? '' : styles.rowOff}`}>
              <div className={styles.offer}>
                <span className={styles.code}>{promo.code}</span>
                <span className={styles.detail}>
                  {promo.minOrderPiasters > 0
                    ? t('promo.minOrder', {
                        amount: formatCount(Math.round(promo.minOrderPiasters / 100), locale),
                      })
                    : t('promo.noMinimum')}
                  {' · '}
                  {promo.endsAt === null
                    ? t('promo.noEnd')
                    : t('promo.endsOn', { date: promo.endsAt })}
                </span>
                <span className={styles.detail}>
                  {t('promo.redemptions', {
                    count: formatCount(promo.redemptions, locale),
                  })}
                </span>
              </div>

              <span className={styles.value}>{offerValue(promo)}</span>

              <div className={styles.rowToggle}>
                {promo.active ? null : <Pill tone="neutral">{t('promo.off')}</Pill>}
                <Toggle
                  checked={promo.active}
                  label={t('promo.switch')}
                  hint={t('promo.activeHint', { code: promo.code })}
                  onChange={() => state.toggle(promo.id)}
                />
              </div>
            </div>
          ))}
        </div>
      )}

      <div className={styles.footer}>
        <span className={styles.countLine}>{t('promo.createSoon')}</span>
        <div className={styles.footerActions}>
          <Button variant="secondary" disabled>
            {t('promo.create')}
          </Button>
        </div>
      </div>
    </div>
  );
}
