'use client';

// One rider in the queue: who they are, whether they can ride, the cash they
// hold for Marketak, the vendor they are tied to, and the one decision that
// moves them. The vendor picker only appears on an approved rider: a vendor is
// linked after approval, so a request has nothing to link yet.
import { Button } from '@/components/ui/Button';
import { Pill, type Tone } from '@/components/ui/Pill';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { TableCell, TableRow } from '@/components/ui/Table';
import { useI18n } from '@/i18n';
import {
  decisionsFor,
  type AdminRider,
  type RiderDecision,
  type RiderStatus,
  type RiderVendorOption,
} from '../../domain/riders';
import { riderDecisionLabelKey, riderDecisionToken, riderHintKey } from '../plain-riders';
import styles from './riders.module.css';

const STATUS_TONE: Record<RiderStatus, Tone> = {
  requested: 'warning',
  approved: 'success',
  rejected: 'error',
  revoked: 'error',
};

export function RiderTableRow({
  rider,
  vendors,
  busy,
  onDecide,
  onLink,
}: {
  rider: AdminRider;
  vendors: RiderVendorOption[];
  busy: boolean;
  onDecide: (userId: string, decision: RiderDecision, generation: string | null) => void;
  onLink: (userId: string, vendorId: string | null) => void;
}) {
  const { t, locale } = useI18n();
  const name = rider.name || rider.email || rider.userId;
  const contact = [rider.email, rider.phone].filter(Boolean).join(' · ');
  // every decision names the state it was taken on; without that token the
  // buttons stay off rather than sending a decision the server must refuse
  const token = riderDecisionToken(rider.decisionRevision);
  const approved = rider.status === 'approved';

  return (
    <TableRow>
      <TableCell wrap>
        <div className={styles.identity}>
          <span className={styles.name}>{name}</span>
          {contact ? (
            <span className={styles.meta} dir="ltr">
              {contact}
            </span>
          ) : null}
          <span className={styles.rowHint}>{t(riderHintKey(rider))}</span>
        </div>
      </TableCell>
      <TableCell>
        <div className={styles.pills}>
          <Pill tone={STATUS_TONE[rider.status]} dot>
            {t(`admin.riders.status.${rider.status}`)}
          </Pill>
          {approved ? (
            <Pill tone={rider.isOnline ? 'success' : 'neutral'} dot>
              {t(rider.isOnline ? 'admin.riders.online' : 'admin.riders.offline')}
            </Pill>
          ) : null}
        </div>
      </TableCell>
      <TableCell numeric>
        <PriceLabel piasters={rider.owesPiasters} />
      </TableCell>
      <TableCell>
        {approved ? (
          <label className={styles.selectLabel}>
            <span className="visually-hidden">{t('admin.riders.vendor')}</span>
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
        ) : (
          <span className={styles.meta}>{t('admin.riders.noVendor')}</span>
        )}
      </TableCell>
      <TableCell>
        <div className={styles.actions}>
          {decisionsFor(rider.status).map((decision) => (
            <Button
              key={decision}
              variant={decision === 'approve' || decision === 'restore' ? 'secondary' : 'quiet'}
              disabled={busy || token === null}
              onClick={() => onDecide(rider.userId, decision, token)}
            >
              {busy ? t('common.working') : t(riderDecisionLabelKey(decision))}
            </Button>
          ))}
        </div>
      </TableCell>
    </TableRow>
  );
}
