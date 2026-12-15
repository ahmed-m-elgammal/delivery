'use client';

import { Button } from '@/components/ui/Button';
import { Pill, type Tone } from '@/components/ui/Pill';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { decisionsFor, type AdminRider, type RiderDecision, type RiderStatus, type RiderVendorOption } from '../../domain/riders';
import { riderDecisionLabelKey, riderDecisionVersion, riderHintKey } from '../plain-riders';
import styles from './riders.module.css';

const STATUS_TONE: Record<RiderStatus, Tone> = {
  requested: 'warning',
  approved: 'success',
  rejected: 'error',
  revoked: 'error',
};

export function RiderRow({
  rider,
  vendors,
  busy,
  onDecide,
  onLink,
}: {
  rider: AdminRider;
  vendors: RiderVendorOption[];
  busy: boolean;
  onDecide: (userId: string, decision: RiderDecision, requestedAt: string | null) => void;
  onLink: (userId: string, vendorId: string | null) => void;
}) {
  const { t, locale } = useI18n();
  const name = rider.name || rider.email || rider.userId;
  // a decision on the queue names the request it was taken on; a revoke or a
  // restore acts on a row that is not a pending request
  const version = riderDecisionVersion(rider.status, rider.requestedAt);
  return (
    <li className={styles.row}>
      <div className={styles.identity}>
        <span className={styles.name}>{name}</span>
        <span className={styles.meta} dir="ltr">
          {[rider.email, rider.phone].filter(Boolean).join(' · ')}
        </span>
        <span className={styles.rowHint}>{t(riderHintKey(rider))}</span>
      </div>
      <div className={styles.pills}>
        <Pill tone={STATUS_TONE[rider.status]}>{t(`admin.riders.status.${rider.status}`)}</Pill>
        {rider.status === 'approved' ? (
          <Pill tone={rider.isOnline ? 'success' : 'neutral'}>
            {t(rider.isOnline ? 'admin.riders.online' : 'admin.riders.offline')}
          </Pill>
        ) : null}
      </div>
      <dl className={styles.facts}>
        <div className={styles.fact}>
          <dt>{t('admin.riders.owes')}</dt>
          <dd>
            <PriceLabel piasters={rider.owesPiasters} />
          </dd>
        </div>
      </dl>
      {rider.status === 'approved' ? (
        <label className={styles.selectLabel}>
          <span>{t('admin.riders.vendor')}</span>
          <select
            className={styles.select}
            value={rider.vendorId ?? ''}
            disabled={busy}
            onChange={(event) => onLink(rider.userId, event.target.value || null)}
          >
            <option value="">{t('admin.riders.noVendor')}</option>
            {vendors.map((vendor) => (
              <option key={vendor.id} value={vendor.id}>
                {locale === 'ar' ? vendor.nameAr : vendor.nameEn}
              </option>
            ))}
          </select>
        </label>
      ) : null}
      <div className={styles.actions}>
        {decisionsFor(rider.status).map((decision) => (
          <Button
            key={decision}
            variant={decision === 'approve' ? 'primary' : 'secondary'}
            disabled={busy}
            onClick={() => onDecide(rider.userId, decision, version)}
          >
            {busy ? t('common.working') : t(riderDecisionLabelKey(rider.status, decision))}
          </Button>
        ))}
      </div>
    </li>
  );
}
