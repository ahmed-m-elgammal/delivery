'use client';

// The two rows the promos tables draw: the platform's own codes and the codes a
// vendor asked for. Lifted out of the screen so the screen stays under the
// 350-line cap; the helpers they read come in as one object, so the wording and
// the counts stay the screen's.
import { PriceLabel } from '@/components/ui/PriceLabel';
import { RowAction } from '@/components/ui/RowAction';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeaderCell,
  TableRow,
} from '@/components/ui/Table';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import {
  PROMO_FILTERS,
  canDecide,
  filterPromos,
  type Promo,
  type PromoFilter,
  type VendorPromo,
} from '../../domain/promos';
import type { AdminPromosState } from '../useAdminPromos';
import { PromoDiscount } from './PromoDiscount';
import styles from './promos.module.css';

export interface PromoRowHelpers {
  t: ReturnType<typeof import('@/i18n').useI18n>['t'];
  locale: ReturnType<typeof import('@/i18n').useI18n>['locale'];
  /** The screen's own actions: busy marks the row being written, the rest are
   *  the buttons a promo can offer. */
  state: AdminPromosState;
  count: (value: number) => string;
  range: (startsAt: string, expiresAt: string) => string;
  uses: (value: number, limit: number | null) => string;
}

export function PlatformPromoRow({ promo, h }: { promo: Promo; h: PromoRowHelpers }) {
  const { t, locale, state, count, range, uses } = h;
  return (
    <TableRow key={promo.id}>
      <TableCell>
        <span className={styles.code} dir="ltr">
          {promo.code}
        </span>
      </TableCell>
      <TableCell>
        <PromoDiscount discountType={promo.discountType} value={promo.value} />
      </TableCell>
      <TableCell muted>{t(`adminPromos.applies.${promo.appliesTo}`)}</TableCell>
      <TableCell muted>{range(promo.startsAt, promo.expiresAt)}</TableCell>
      <TableCell numeric>{uses(promo.uses, promo.totalLimit)}</TableCell>
      <TableCell numeric>
        <PriceLabel piasters={promo.discountGiven} />
      </TableCell>
      <TableCell>
        <span className={styles.state} data-state={promo.state}>
          {t(`adminPromos.state.${promo.state}`)}
        </span>
      </TableCell>
      <TableCell>
        <span className={styles.rowActions}>
          <RowAction
            kind="edit"
            label={t('adminPromos.edit')}
            busy={state.busy}
            onAct={() => state.edit(promo)}
          />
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
        </span>
      </TableCell>
    </TableRow>
  );
}

export function VendorPromoRow({ promo, h }: { promo: VendorPromo; h: PromoRowHelpers }) {
  const { t, locale, state, count, range, uses } = h;
  return (
    <TableRow key={promo.id}>
      <TableCell>
        <span className={styles.code} dir="ltr">
          {promo.code}
        </span>
      </TableCell>
      <TableCell wrap>
        <bdi>{locale === 'ar' ? promo.vendorName.ar : promo.vendorName.en}</bdi>
      </TableCell>
      <TableCell>
        <PromoDiscount discountType={promo.discountType} value={promo.value} />
      </TableCell>
      <TableCell muted>{range(promo.startsAt, promo.expiresAt)}</TableCell>
      <TableCell numeric>{uses(promo.uses, promo.totalLimit)}</TableCell>
      <TableCell numeric>
        <PriceLabel piasters={promo.discountGiven} />
      </TableCell>
      <TableCell>
        <span className={styles.state} data-state={promo.status}>
          {t(`adminPromos.vendorStatus.${promo.status}`)}
        </span>
      </TableCell>
      <TableCell>
        <span className={styles.rowActions}>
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
        </span>
      </TableCell>
    </TableRow>
  );
}
