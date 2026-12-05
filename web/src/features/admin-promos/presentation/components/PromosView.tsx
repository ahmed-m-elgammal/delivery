'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { Pill, type Tone } from '@/components/ui/Pill';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { RowAction } from '@/components/ui/RowAction';
import { useI18n } from '@/i18n';
import { formatCount, formatDay } from '@/lib/format';
import { cairoDayIso } from '@/features/hours/domain/hours';
import { countNoun } from '@/features/admin-ops/domain/counts-copy';
import { listState, toolbarCreate, PROMO_FILTERS, type Promo, type PromoState, subtitleKey } from '../../domain/promos';
import type { AdminPromosState } from '../useAdminPromos';
import { PromoForm } from './PromoForm';
import styles from './promos.module.css';

const STATE_TONE: Record<PromoState, Tone> = {
  live: 'success',
  scheduled: 'neutral',
  ended: 'neutral',
  off: 'error',
};

function Discount({ promo }: { promo: Promo }) {
  const { t, locale } = useI18n();
  if (promo.discountType === 'free_delivery' || promo.value === null) {
    return <>{t('adminPromos.type.free_delivery')}</>;
  }
  if (promo.discountType === 'fixed') return <PriceLabel piasters={promo.value} />;
  return <>{`${formatCount(promo.value, locale)}%`}</>;
}

function PromoRow({ promo, state }: { promo: Promo; state: AdminPromosState }) {
  const { t, locale } = useI18n();
  const first = cairoDayIso(new Date(promo.startsAt).getTime());
  const last = cairoDayIso(new Date(promo.expiresAt).getTime() - 1);
  const uses = promo.totalLimit === null
    ? t('adminPromos.uses', { count: countNoun(t, locale, promo.uses, 'use') })
    : t('adminPromos.usesOf', {
        count: countNoun(t, locale, promo.uses, 'use'),
        limit: countNoun(t, locale, promo.totalLimit, 'use'),
      });
  return (
    <li className={styles.row}>
      <div className={styles.identity}>
        <span className={styles.name} dir="ltr">
          {promo.code}
        </span>
        <span className={styles.meta}>
          <Discount promo={promo} /> · {t(`adminPromos.applies.${promo.appliesTo}`)} ·{' '}
          {t('adminPromos.range', { from: formatDay(first, locale), to: formatDay(last, locale) })}
        </span>
        <span className={styles.meta}>
          {uses} · {t('adminPromos.given')} <PriceLabel piasters={promo.discountGiven} />
        </span>
      </div>
      <Pill tone={STATE_TONE[promo.state]}>{t(`adminPromos.state.${promo.state}`)}</Pill>
      <div className={styles.rowActions}>
        <Button variant="secondary" disabled={state.busy} onClick={() => state.edit(promo)}>
          {t('adminPromos.edit')}
        </Button>
        {promo.state === 'off' ? (
          <RowAction
            kind="turnOn"
            label={t('adminPromos.turnOn')}
            busy={state.busy}
            onAct={() => void state.toggle(promo)}
          />
        ) : (
          <RowAction
            kind="turnOff"
            label={t('adminPromos.turnOff')}
            busy={state.busy}
            confirm={{
              title: t('adminPromos.confirmTurnOff'),
              body: t('adminPromos.confirmTurnOffBody'),
              confirmLabel: t('adminPromos.confirmTurnOffCta'),
              cancelLabel: t('adminPromos.cancel'),
            }}
            onAct={() => void state.toggle(promo)}
          />
        )}
      </div>
    </li>
  );
}

export function PromosView({ state }: { state: AdminPromosState }) {
  const { t, locale } = useI18n();

  if (state.status === 'loading') {
    return (
      <div className={styles.page}>
        <p className={styles.note}>{t('common.loading')}</p>
      </div>
    );
  }
  if (state.status === 'error') {
    return (
      <div className={styles.page}>
        <EmptyState title={t('adminPromos.loadError')} hint={t('adminPromos.loadErrorHint')} />
        <Button variant="secondary" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }

  return (
    <div className={styles.page}>
      <p className={styles.note}>
        {t(subtitleKey(state.promos.length), { live: formatCount(state.live, locale) })}
      </p>
      {state.draft ? (
        <PromoForm state={state} />
      ) : (
        <div className={styles.toolbar}>
          {/* Only a true-empty list hides the create button, because the empty
              state carries it. A filter that matches nothing keeps it: the
              filters stay, and the way out of a filter is not the only action. */}
          {toolbarCreate(state.promos.length) ? (
            <Button onClick={state.startNew}>{t('adminPromos.new')}</Button>
          ) : null}
          <div className={styles.filters} role="group" aria-label={t('adminPromos.filterLabel')}>
            {PROMO_FILTERS.map((filter) => (
              <Button
                key={filter}
                variant="quiet"
                aria-pressed={state.filter === filter}
                onClick={() => state.setFilter(filter)}
              >
                {t(`adminPromos.filter.${filter}`)}
              </Button>
            ))}
          </div>
        </div>
      )}
      {listState(state.promos.length, state.visible.length) !== 'rows' ? (
        listState(state.promos.length, state.visible.length) === 'empty' ? (
          <EmptyState
            title={t('adminPromos.empty')}
            hint={t('adminPromos.emptyHint')}
            action={
              <Button variant="secondary" onClick={state.startNew}>
                {t('adminPromos.new')}
              </Button>
            }
          />
        ) : (
          <EmptyState
            title={t('adminPromos.noMatchTitle')}
            hint={t('adminPromos.noMatchHint')}
            action={
              <Button variant="secondary" onClick={() => state.setFilter('all')}>
                {t('adminPromos.clearFilter')}
              </Button>
            }
          />
        )
      ) : (
        <ul className={styles.list}>
          {state.visible.map((promo) => (
            <PromoRow key={promo.id} promo={promo} state={state} />
          ))}
        </ul>
      )}
      {state.failure && !state.draft ? (
        <span className={styles.error} role="alert">
          {t(`adminPromos.error.${state.failure}`)}
        </span>
      ) : null}
    </div>
  );
}
