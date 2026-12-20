'use client';

import { Avatar } from '@/components/ui/Avatar';
import { IconPhone } from '@/components/ui/icons';
import { Pill } from '@/components/ui/Pill';
import { isolate } from '@/features/admin-admins/presentation/bidi';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { formatCount, formatPlural, minutesSince } from '@/lib/format';
import { riderSlot, telHref } from '../../../admin-orders/domain/order-actions';
import {
  cardLateLine,
  lateMinutesPhrase,
  type LatePart,
} from '../../../admin-orders/presentation/plain-orders';
import { splitElapsed } from '../../../admin-orders/domain/orders';
import type { AdminOrderRow, OrderStatusStep } from '../../../admin-orders/domain/orders';
import styles from './board-card.module.css';

interface BoardCardProps {
  row: AdminOrderRow;
  steps: OrderStatusStep[];
  now: number;
  /** The worst part of this order that is past the limit for its step, if any. */
  late?: LatePart;
  onOpen: (id: string) => void;
}

/**
 * The dense card for the live board: scanned, not read. It shows the step, the
 * code and how long the order has waited, who to call and who has it. Anything
 * that writes lives in the detail sheet, opened by tapping the card.
 */
export function BoardCard({ row, steps, now, late, onOpen }: BoardCardProps) {
  const { t, locale } = useI18n();
  const step = steps.find((candidate) => candidate.code === row.statusCode);
  const { hours, minutes } = splitElapsed(minutesSince(row.placedAt, now));
  const elapsed =
    hours > 0
      ? t('admin.orders.elapsedHours', {
          hours: formatCount(hours, locale),
          minutes: formatCount(minutes, locale),
        })
      : t('admin.orders.elapsedMinutes', { minutes: formatCount(minutes, locale) });
  const slot = riderSlot(row);
  // The stuck screen is the one place that knows a part went past its limit, so
  // the card's colour and its late line both come from there, never from the
  // stage alone.
  const lateLine = late ? cardLateLine(late, now, (value) => formatCount(value, locale)) : null;
  // one minute is not "1 minutes": the phrase goes through the plural family
  const lateOver = lateLine ? lateMinutesPhrase(lateLine.minutes, locale, t) : '';
  const items = formatPlural(row.itemCount, locale, t, {
    one: 'admin.orders.items.one',
    two: 'admin.orders.items.two',
    few: 'admin.orders.items.few',
    many: 'admin.orders.items.many',
  });

  return (
    // The whole card opens the order, and the Details button is the control that
    // does it: its hit area is stretched over the card in the stylesheet, so a
    // tap anywhere works and a keyboard user reaches the same action with Tab
    // and Enter. The card itself stays an article with no handler, because a
    // click on a div is a control only a mouse can find.
    <article className={styles.card}>
      <header className={styles.head}>
        <span className={styles.elapsed}>{elapsed}</span>
        <span className={styles.ident}>
          <Pill tone={lateLine ? 'warning' : step?.tone ?? 'neutral'}>
            {step ? t(step.labelKey) : row.statusCode}
          </Pill>
          <span className={styles.code} dir="ltr">
            {row.code}
          </span>
        </span>
      </header>

      <div className={styles.customer}>
        <span className={styles.line}>
          <Avatar
            size="sm"
            name={row.customer.name}
            seed={`${row.customer.name}${row.customer.phone}`}
            label={row.customer.name}
          />
          <span className={styles.name}>{row.customer.name}</span>
        </span>
        <a
          className={styles.call}
          href={telHref(row.customer.phone)}
          aria-label={t('admin.orders.callCustomer')}
          title={t('admin.orders.callCustomer')}
        >
          <IconPhone />
        </a>
      </div>

      {/* The number keeps a row of its own. In the name's row it was squeezed
          under the call button at the board's narrowest column, which is a
          digit a vendor reads out to a rider and never gets back. */}
      <a className={styles.phone} href={telHref(row.customer.phone)} dir="ltr">
        {row.customer.phone}
      </a>

      <p className={row.rider ? styles.rider : slot === 'unassigned' ? styles.noRider : styles.rider}>
        {row.rider ? row.rider.name : slot === 'unassigned' ? t('admin.board.noRider') : t(`admin.orders.slot.${slot}`)}
      </p>

      {lateLine ? (
        <p className={styles.late}>
          {t(`admin.plain.orders.line.late.${lateLine.waitingOn}`, { over: lateOver })}
        </p>
      ) : null}

      <div className={styles.foot}>
        <span className={styles.meta}>
          {items} · <PriceLabel piasters={row.totalPiasters} />
        </span>
        <button
          type="button"
          className={styles.details}
          aria-label={t('admin.board.detailsFor', { code: isolate(row.code) })}
          onClick={() => onOpen(row.id)}
        >
          {t('admin.board.details')}
        </button>
      </div>
    </article>
  );
}
