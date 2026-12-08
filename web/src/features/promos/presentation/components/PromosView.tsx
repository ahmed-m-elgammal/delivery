'use client';

import { Pill, type Tone } from '@/components/ui/Pill';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { Toggle } from '@/components/ui/Toggle';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { formatDate, formatCount, formatPlural } from '@/lib/format';
import { useI18n } from '@/i18n';
import { isEnded, isLive, type Promo, type PromoFilter, type PromoStatus } from '../../domain/promos';
import type { PromosState } from '../usePromos';
import styles from './promos.module.css';

const FILTERS: PromoFilter[] = ['all', 'live', 'off'];

const STATUS_KEY: Record<PromoStatus, string> = {
  draft: 'promo.statusDraft',
  pending: 'promo.statusPending',
  active: 'promo.statusActive',
  rejected: 'promo.statusRejected',
  expired: 'promo.statusExpired',
};

const STATUS_TONE: Record<PromoStatus, Tone> = {
  draft: 'neutral',
  pending: 'warning',
  active: 'success',
  rejected: 'error',
  expired: 'neutral',
};

export function PromosView({ state }: { state: PromosState }) {
  const { t, locale } = useI18n();

  const statusOf = (promo: Promo): PromoStatus => (isEnded(promo) ? 'expired' : promo.status);

  if (state.status === 'loading') {
    return (
      <div className={styles.page}>
        <p className={styles.detail}>{t('common.loading')}</p>
      </div>
    );
  }

  if (state.status === 'error') {
    return (
      <div className={styles.page}>
        <EmptyState title={t('promo.errorTitle')} hint={t('promo.errorHint')} />
        <div>
          <Button variant="secondary" onClick={state.reload}>
            {t('common.retry')}
          </Button>
        </div>
      </div>
    );
  }

  const valueLabel = (promo: Promo) => {
    if (promo.kind === 'percent') {
      return t('promo.percentOff', { value: formatCount(promo.value, locale) });
    }
    if (promo.kind === 'delivery') return t('promo.freeDelivery');
    return (
      <>
        {locale === 'ar' ? t('promo.discountWord') : null} <PriceLabel piasters={promo.value} />{' '}
        {locale === 'ar' ? null : t('promo.discountWord')}
      </>
    );
  };

  return (
    <div className={styles.page}>
      <header className={styles.header}>
        <p className={styles.subtitle}>{t('promo.subtitle')}</p>
        <p className={styles.detail}>{t('promo.approvalNote')}</p>
        {state.failure ? (
          <p className={styles.failure} role="status">
            {t('promo.saveFailed')}
          </p>
        ) : null}
      </header>

      <div className={styles.filters}>
        {FILTERS.map((filter) => (
          <button
            key={filter}
            type="button"
            className={`${styles.filter} ${state.filter === filter ? styles.filterActive : ''}`}
            aria-pressed={state.filter === filter}
            onClick={() => state.setFilter(filter)}
          >
            {t(`promo.filter.${filter}`)}
          </button>
        ))}
      </div>

      {state.promos.length === 0 ? null : (
        <span className={styles.countLine}>
          {formatPlural(state.active, locale, t, {
            one: 'promo.live.one',
            two: 'promo.live.two',
            few: 'promo.live.few',
            many: 'promo.live.many',
          })}
        </span>
      )}

      {state.visible.length === 0 ? (
        <div className={styles.list}>
          <div className={styles.empty}>
            {state.promos.length === 0 ? (
              // Nothing to filter to: a plain statement, no next step to offer.
              <span className={styles.emptyTitle}>{t('promo.emptyTitle')}</span>
            ) : (
              // The promos are there, the filter is hiding them.
              <>
                <span className={styles.emptyTitle}>{t('promo.noMatch')}</span>
                <span>{t('promo.noMatchHint')}</span>
              </>
            )}
          </div>
        </div>
      ) : (
        <div className={styles.list}>
          {state.visible.map((promo) => {
            const status = statusOf(promo);
            const live = isLive(promo);
            const toggleable = state.canToggle(promo) && status !== 'expired';
            return (
              <div key={promo.id} className={`${styles.row} ${live ? '' : styles.rowOff}`}>
                <div className={styles.offer}>
                  <span className={styles.code}>{promo.code}</span>
                  <span className={styles.detail}>
                    {promo.minOrderPiasters > 0 ? (
                      <>
                        {t('promo.minOrder')} <PriceLabel piasters={promo.minOrderPiasters} />
                      </>
                    ) : (
                      t('promo.noMinimum')
                    )}
                    {'\u00A0· '}
                    {promo.expiresAt === null
                      ? t('promo.noEnd')
                      : t('promo.endsOn', { date: formatDate(promo.expiresAt, locale) })}
                  </span>
                  <span className={styles.detail}>
                    {status === 'draft' || status === 'pending' ? (
                      <>
                        {t('promo.startsOn', { date: formatDate(promo.startsAt, locale) })}
                        {' · '}
                      </>
                    ) : null}
                    {formatPlural(promo.redemptions, locale, t, {
                      one: 'promo.uses.one',
                      two: 'promo.uses.two',
                      few: 'promo.uses.few',
                      many: 'promo.uses.many',
                    })}
                  </span>
                </div>

                <span className={styles.value}>{valueLabel(promo)}</span>

                <div className={styles.rowToggle}>
                  <Pill tone={STATUS_TONE[status]}>{t(STATUS_KEY[status])}</Pill>
                  {/* A row the vendor cannot switch carries no switch at all: the
                      pill already names the state, and a control that can never
                      move is decoration that looks interactive. */}
                  {toggleable ? (
                    <Toggle
                      checked={live}
                      label={t('promo.switch')}
                      hint={t(
                        live
                          ? 'promo.hintOn'
                          : status === 'draft'
                            ? 'promo.hintOff'
                            : `promo.hint.${status}`,
                        { code: promo.code },
                      )}
                      onChange={() => void state.toggle(promo.id)}
                      disabled={state.busy}
                    />
                  ) : null}
                </div>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
}
