'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { Pill, type Tone } from '@/components/ui/Pill';
import { RowAction } from '@/components/ui/RowAction';
import { useI18n } from '@/i18n';
import { formatDay } from '@/lib/format';
import { cairoDayIso } from '@/features/hours/domain/hours';
import { offerState, type Offer, type OfferState } from '../../domain/offers';
import type { AdminOffersState } from '../useAdminOffers';
import { OfferForm } from './OfferForm';
import styles from './offers.module.css';

const STATE_TONE: Record<OfferState, Tone> = {
  live: 'success',
  scheduled: 'neutral',
  ended: 'neutral',
  off: 'error',
};

function OfferRow({ offer, state }: { offer: Offer; state: AdminOffersState }) {
  const { t, locale } = useI18n();
  const current = offerState(offer, state.nowMs);
  const first = cairoDayIso(new Date(offer.startsAt).getTime());
  const last = cairoDayIso(new Date(offer.endsAt).getTime() - 1);
  const title = locale === 'ar' ? offer.titleAr : offer.titleEn;
  return (
    <li className={styles.row}>
      <div className={styles.identity}>
        <span className={styles.name}>{title}</span>
        <span className={styles.meta}>
          {t('offers.range', { from: formatDay(first, locale), to: formatDay(last, locale) })}
          {offer.promoCode ? ` · ${offer.promoCode}` : ''}
        </span>
      </div>
      <Pill tone={STATE_TONE[current]}>{t(`offers.state.${current}`)}</Pill>
      <div className={styles.rowActions}>
        <Button variant="secondary" disabled={state.busy} onClick={() => state.edit(offer)}>
          {t('offers.edit')}
        </Button>
        {offer.isActive ? (
          <RowAction
            kind="turnOff"
            label={t('offers.turnOff')}
            busy={state.busy}
            confirm={{
              title: t('offers.confirmTurnOff'),
              body: t('offers.confirmTurnOffBody'),
              confirmLabel: t('offers.confirmTurnOffCta'),
              cancelLabel: t('offers.cancel'),
            }}
            onAct={() => void state.toggle(offer)}
          />
        ) : (
          <RowAction
            kind="turnOn"
            label={t('offers.turnOn')}
            busy={state.busy}
            onAct={() => void state.toggle(offer)}
          />
        )}
        <RowAction
          kind="delete"
          label={t('offers.delete')}
          busy={state.busy}
          confirm={{
            title: t('offers.confirmDelete'),
            body: t('offers.confirmDeleteBody'),
            confirmLabel: t('offers.confirmDeleteCta'),
            cancelLabel: t('offers.cancel'),
          }}
          onAct={() => void state.remove(offer)}
        />
      </div>
    </li>
  );
}

export function OffersView({ state }: { state: AdminOffersState }) {
  const { t } = useI18n();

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
        <EmptyState title={t('offers.loadError')} hint={t('offers.loadErrorHint')} />
        <Button variant="secondary" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }

  return (
    <div className={styles.page}>
      <p className={styles.note}>{t('offers.subtitle')}</p>
      {state.draft ? (
        <OfferForm state={state} />
      ) : (
        <div>
          <Button onClick={state.startNew}>{t('offers.new')}</Button>
        </div>
      )}
      {state.offers.length === 0 ? (
        <EmptyState title={t('offers.empty')} hint={t('offers.emptyHint')} />
      ) : (
        <ul className={styles.list}>
          {state.offers.map((offer) => (
            <OfferRow key={offer.id} offer={offer} state={state} />
          ))}
        </ul>
      )}
      {state.failure && !state.draft ? (
        <span className={styles.error} role="alert">
          {t(`offers.error.${state.failure}`)}
        </span>
      ) : null}
    </div>
  );
}
