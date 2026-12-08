'use client';

// The vendor's half of the promo lifecycle, on the admin's screen: a code a
// vendor submitted waits here until an admin decides it. Approving puts it
// live; rejecting leaves it refused. Nothing on this list edits a vendor's
// code, because editing someone else's offer is not what approval means.
import { EmptyState } from '@/components/ui/EmptyState';
import { Pill, type Tone } from '@/components/ui/Pill';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { RowAction } from '@/components/ui/RowAction';
import { useI18n } from '@/i18n';
import { formatDay } from '@/lib/format';
import { countNoun } from '@/features/admin-ops/domain/counts-copy';
import { cairoDayIso } from '@/features/hours/domain/hours';
import {
  canDecide,
  type VendorPromo,
  type VendorPromoStatus,
} from '../../domain/promos';
import type { AdminPromosState } from '../useAdminPromos';
import { PromoDiscount } from './PromoDiscount';
import styles from './promos.module.css';

const STATUS_TONE: Record<VendorPromoStatus, Tone> = {
  draft: 'neutral',
  pending: 'warning',
  active: 'success',
  rejected: 'error',
  expired: 'neutral',
};

function VendorRow({ promo, state }: { promo: VendorPromo; state: AdminPromosState }) {
  const { t, locale } = useI18n();
  const first = cairoDayIso(new Date(promo.startsAt).getTime());
  const last = cairoDayIso(new Date(promo.expiresAt).getTime() - 1);
  const vendor = locale === 'ar' ? promo.vendorName.ar : promo.vendorName.en;
  return (
    <li className={styles.row}>
      <div className={styles.identity}>
        <span className={styles.name} dir="ltr">
          {promo.code}
        </span>
        <span className={styles.meta}>
          {vendor} · <PromoDiscount discountType={promo.discountType} value={promo.value} /> ·{' '}
          {t('adminPromos.range', { from: formatDay(first, locale), to: formatDay(last, locale) })}
        </span>
        <span className={styles.meta}>
          {t('adminPromos.uses', { count: countNoun(t, locale, promo.uses, 'use') })} ·{' '}
          {t('adminPromos.given')} <PriceLabel piasters={promo.discountGiven} />
        </span>
      </div>
      <Pill tone={STATUS_TONE[promo.status]}>{t(`adminPromos.vendorStatus.${promo.status}`)}</Pill>
      <div className={styles.rowActions}>
        {canDecide(promo) ? (
          <>
            <RowAction
              kind="turnOn"
              label={t('adminPromos.approve')}
              busy={state.busy}
              confirm={{
                title: t('adminPromos.confirmApprove'),
                body: t('adminPromos.confirmApproveBody'),
                confirmLabel: t('adminPromos.confirmApproveCta'),
                cancelLabel: t('adminPromos.cancel'),
              }}
              onAct={() => void state.approve(promo)}
            />
            <RowAction
              kind="turnOff"
              label={t('adminPromos.reject')}
              busy={state.busy}
              confirm={{
                title: t('adminPromos.confirmReject'),
                body: t('adminPromos.confirmRejectBody'),
                confirmLabel: t('adminPromos.confirmRejectCta'),
                cancelLabel: t('adminPromos.cancel'),
              }}
              onAct={() => void state.reject(promo)}
            />
          </>
        ) : null}
      </div>
    </li>
  );
}

export function VendorPromoQueue({ state }: { state: AdminPromosState }) {
  const { t } = useI18n();
  return (
    <section className={styles.queue} aria-labelledby="vendor-promos-title">
      <h2 className={styles.queueTitle} id="vendor-promos-title">
        {t('adminPromos.vendorQueue')}
      </h2>
      <p className={styles.meta}>{t('adminPromos.vendorQueueHint')}</p>
      {state.vendorCodes.length === 0 ? (
        <EmptyState title={t('adminPromos.vendorQueueEmpty')} />
      ) : (
        <ul className={styles.list}>
          {state.vendorCodes.map((promo) => (
            <VendorRow key={promo.id} promo={promo} state={state} />
          ))}
        </ul>
      )}
    </section>
  );
}
