'use client';

// Offers: what the shop says it is offering, and where each claim stands.
//
// Nothing on this screen publishes a claim. A submit writes a pending row and an
// admin reviews it (0341), so the copy promises a review, never that customers
// are already seeing it - and a rejected claim shows the reviewer's own words
// beside it, so the vendor learns why instead of guessing.
import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import { localFromIso, offerState, type VendorOffer } from '../../domain/vendor-offer';
import type { VendorOffersState } from '../useVendorOffers';
import styles from './vendor-offers.module.css';

export function VendorOffersView({ state }: { state: VendorOffersState }) {
  const { t } = useI18n();
  const [labelEn, setLabelEn] = useState('');
  const [labelAr, setLabelAr] = useState('');
  const [startsAt, setStartsAt] = useState('');
  const [endsAt, setEndsAt] = useState('');
  const now = new Date();

  const send = async () => {
    const sent = await state.submit({ labelEn, labelAr, startsAt, endsAt });
    if (!sent) return;
    setLabelEn('');
    setLabelAr('');
    setStartsAt('');
    setEndsAt('');
  };

  const chip = (offer: VendorOffer) => {
    const where = offerState(offer, now);
    const className = [
      styles.chip,
      where === 'live' ? styles.chipLive : '',
      where === 'rejected' ? styles.chipRejected : '',
    ]
      .filter(Boolean)
      .join(' ');
    return <span className={className}>{t(`offers.status.${where}`)}</span>;
  };

  return (
    <div className={styles.page}>
      <section className={styles.card}>
        <h2 className={styles.cardTitle}>{t('offers.formTitle')}</h2>
        <p className={styles.hint}>{t('offers.formHint')}</p>

        <div className={styles.field}>
          <label className={styles.label} htmlFor="offer-en">
            {t('offers.labelEn')}
          </label>
          <input
            id="offer-en"
            className={styles.input}
            value={labelEn}
            maxLength={60}
            onChange={(event) => setLabelEn(event.target.value)}
          />
        </div>

        <div className={styles.field}>
          <label className={styles.label} htmlFor="offer-ar">
            {t('offers.labelAr')}
          </label>
          <input
            id="offer-ar"
            className={`${styles.input} ${styles.arabic}`}
            value={labelAr}
            maxLength={60}
            onChange={(event) => setLabelAr(event.target.value)}
          />
        </div>

        <div className={styles.field}>
          <label className={styles.label} htmlFor="offer-start">
            {t('offers.startsAt')}
          </label>
          <input
            id="offer-start"
            className={styles.input}
            type="datetime-local"
            value={startsAt}
            onChange={(event) => setStartsAt(event.target.value)}
          />
        </div>

        <div className={styles.field}>
          <label className={styles.label} htmlFor="offer-end">
            {t('offers.endsAt')}
          </label>
          <input
            id="offer-end"
            className={styles.input}
            type="datetime-local"
            value={endsAt}
            onChange={(event) => setEndsAt(event.target.value)}
          />
        </div>

        {state.error ? (
          <p className={styles.error} role="alert">
            {t(`offers.error.${state.error}`)}
          </p>
        ) : null}
        {state.sent && !state.error ? (
          <p className={styles.saved} role="status">
            {t('offers.sent')}
          </p>
        ) : null}

        <div className={styles.actions}>
          <Button onClick={() => void send()} disabled={state.saving}>
            {state.saving ? t('offers.submitting') : t('offers.submit')}
          </Button>
        </div>
      </section>

      <section className={styles.card}>
        <h2 className={styles.cardTitle}>{t('offers.listTitle')}</h2>
        {state.loading ? (
          <p className={styles.hint} role="status">
            {t('offers.loading')}
          </p>
        ) : state.offers.length === 0 ? (
          <p className={styles.hint}>{t('offers.empty')}</p>
        ) : (
          <ul className={styles.list}>
            {state.offers.map((offer) => (
              <li key={offer.id} className={styles.offer}>
                <div className={styles.offerHead}>
                  <p className={styles.offerLabel}>{offer.labelEn}</p>
                  {chip(offer)}
                </div>
                <p className={`${styles.offerLabel} ${styles.arabic}`}>
                  {offer.labelAr}
                </p>
                <p className={styles.window}>
                  {t('offers.window')} {localFromIso(offer.startsAt)} —{' '}
                  {localFromIso(offer.endsAt)}
                </p>
                {offer.reviewNote ? (
                  <p className={styles.note}>
                    {t('offers.reviewerNote')}: {offer.reviewNote}
                  </p>
                ) : null}
              </li>
            ))}
          </ul>
        )}
      </section>
    </div>
  );
}
