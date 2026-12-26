'use client';

import { Avatar } from '@/components/ui/Avatar';
import { BidiText } from '@/components/ui/BidiText';
import { ClampedText } from '@/components/ui/ClampedText';
import { Button } from '@/components/ui/Button';
import { LinkButton } from '@/components/ui/LinkButton';
import { Pill } from '@/components/ui/Pill';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { formatClock, formatCount, formatPlural, minutesSince } from '@/lib/format';
import {
  directionsUrl,
  hiddenItemCount,
  previewName,
  riderSlot,
  telHref,
} from '../../domain/order-actions';
import type { OrderActions } from '../../domain/order-actions';
import { splitElapsed, vendorLabel } from '../../domain/orders';
import type { AdminOrderRow, OrderStatusStep } from '../../domain/orders';
import { orderPlainKey } from '../plain-orders';
import type { LateLine, LatePart } from '../plain-orders';
import { cardLateLine, lateMinutesPhrase } from '../plain-orders';
import { useOrderCard } from '../useOrderCard';
import { AssignPanel, CancelPanel, ConfirmPanel } from './OrderCardPanels';
import { RefusalPanel } from './RefusalPanel';
import { OrderCardMenu } from './OrderCardMenu';
import styles from './order-card.module.css';

interface OrderCardProps {
  row: AdminOrderRow;
  steps: OrderStatusStep[];
  now: number;
  actions: OrderActions;
  /** The worst part of this order past its step limit, when the stuck screen has one. */
  late?: LatePart;
}

/**
 * One order, with what a person running deliveries needs: where it stands, who
 * has it and who is waiting for it, what it is, and the actions that follow.
 * The list and the live board both render this card.
 */
export function OrderCard({ row, steps, now, actions, late }: OrderCardProps) {
  const { t, locale } = useI18n();
  const card = useOrderCard(row, actions);
  const step = steps.find((candidate) => candidate.code === row.statusCode);
  const open = !(step?.isFinal ?? false);
  const { hours, minutes } = splitElapsed(minutesSince(row.placedAt, now));
  const elapsed =
    hours > 0
      ? t('admin.orders.elapsedHours', {
          hours: formatCount(hours, locale),
          minutes: formatCount(minutes, locale),
        })
      : t('admin.orders.elapsedMinutes', { minutes: formatCount(minutes, locale) });
  // The same live clock as the elapsed line above, and the same formatter as
  // every other count on the card: one card, one clock, one way of printing it.
  const lateLine: LateLine | undefined = late
    ? cardLateLine(late, now, (value) => formatCount(value, locale))
    : undefined;
  // one minute is not "1 minutes": the phrase goes through the plural family
  const lateOver = lateLine ? lateMinutesPhrase(lateLine.minutes, locale, t) : '';
  const plain = orderPlainKey(row, step, lateLine ? { ...lateLine, over: lateOver } : undefined);
  const slot = riderSlot(row);
  // free text the customer typed: spaces at either end are noise, and a note
  // that is only spaces is no note at all (0233 sends null for one)
  const note = row.note?.trim() || null;
  const hidden = hiddenItemCount(row);

  return (
    <article className={styles.card}>
      <header className={styles.head}>
        <div className={styles.headMain}>
          <Pill tone={step?.tone ?? 'neutral'}>{step ? t(step.labelKey) : t('admin.board.otherStatus')}</Pill>
          <span className={styles.code} dir="ltr">
            {row.code}
          </span>
        </div>
        <div className={styles.headTime}>
          <span className={styles.muted}>
            {t('admin.orders.placedAt', { time: formatClock(row.placedAt, locale) })}
          </span>
          {open ? <span className={styles.elapsed}>{elapsed}</span> : null}
        </div>
      </header>

      <p className={styles.plainLine}>{t(plain.key, plain.vars)}</p>

      {row.cancelReason ? (
        <p className={styles.cancelReason}>
          <span className={styles.label}>{t('admin.orders.cancelReason')}</span>{' '}
          <BidiText>{row.cancelReason}</BidiText>
        </p>
      ) : null}

      {row.needsConfirmationCall || row.fulfilment === 'pickup' ? (
        <div className={styles.flags}>
          {row.needsConfirmationCall ? (
            <>
              <Pill tone="warning">{t('admin.orders.callNeeded')}</Pill>
              {/* the hold hides every bag from the shop, so the way out sits
                  next to the pill that announces it (0198) */}
              <Button variant="secondary" onClick={card.openConfirm}>
                {t('admin.orders.releaseHold')}
              </Button>
            </>
          ) : null}
          {row.fulfilment === 'pickup' ? <Pill tone="neutral">{t('admin.orders.pickup')}</Pill> : null}
        </div>
      ) : null}

      <p className={styles.vendors}>
        <BidiText>{vendorLabel(row, locale)}</BidiText>
      </p>

      <div className={styles.people}>
        <section className={styles.person} aria-label={t('admin.orders.customer')}>
          <span className={styles.label}>{t('admin.orders.customer')}</span>
          <span className={styles.personName}>
            <Avatar
              size="sm"
              name={row.customer.name}
              seed={`${row.customer.name}${row.customer.phone}`}
              label={row.customer.name}
            />
            <BidiText>{row.customer.name}</BidiText>
          </span>
          <a className={styles.phone} href={telHref(row.customer.phone)} dir="ltr">
            {row.customer.phone}
          </a>
          <BidiText className={styles.address}>{row.addressLine}</BidiText>
          {row.location ? (
            <a
              className={styles.inlineLink}
              href={directionsUrl(row.location)}
              target="_blank"
              rel="noopener noreferrer"
            >
              {t('admin.orders.directions')}
            </a>
          ) : null}
        </section>

        {/* the two stops on this order's route: who it is going to, and who
            carries it. The tick marks the handover, and only that. */}
        <span className={styles.routeJoin} aria-hidden="true" />

        <section
          className={`${styles.person} ${slot === 'unassigned' && open ? styles.personAlert : ''}`}
          aria-label={t('admin.orders.driver')}
        >
          <span className={styles.label}>{t('admin.orders.driver')}</span>
          {row.rider ? (
            <>
              <span className={styles.personName}>
                <Avatar
                  size="sm"
                  name={row.rider.name}
                  seed={`${row.rider.name}${row.rider.phone}`}
                  label={row.rider.name}
                />
                <BidiText>{row.rider.name}</BidiText>
              </span>
              <a className={styles.phone} href={telHref(row.rider.phone)} dir="ltr">
                {row.rider.phone}
              </a>
            </>
          ) : (
            <span className={slot === 'unassigned' ? styles.unassigned : styles.slotNote}>
              {t(`admin.orders.slot.${slot}`)}
            </span>
          )}
        </section>
      </div>

      {note ? (
        // what the customer asked for on the whole order (0232). The admin is
        // the side that takes the complaint, so it is read here and not looked
        // up in the database.
        <p className={styles.note}>
          <span className={styles.label}>{t('admin.orders.note')}</span>{' '}
          <BidiText>{note}</BidiText>
        </p>
      ) : null}

      <div className={styles.summary}>
        <div className={styles.items}>
          <span className={styles.itemsCount}>
            {formatPlural(row.itemCount, locale, t, {
              one: 'admin.orders.items.one',
              two: 'admin.orders.items.two',
              few: 'admin.orders.items.few',
              many: 'admin.orders.items.many',
            })}
          </span>
          <span className={styles.muted}>
            <BidiText>
              {row.itemPreview
                .map((item) =>
                  t('admin.orders.itemLine', {
                    qty: formatCount(item.quantity, locale),
                    name: previewName(item, locale),
                  }),
                )
                .join(locale === 'ar' ? '، ' : ', ')}
              {hidden > 0 ? ` ${t('admin.orders.moreItems', { count: formatCount(hidden, locale) })}` : ''}
            </BidiText>
          </span>
          {/* the note the customer put on a line, said against that line's name:
              the item list above stays one readable sentence */}
          {row.itemPreview.some((item) => item.note) ? (
            <span className={styles.itemNotes}>
              {row.itemPreview.map((item, index) => {
                if (!item.note) return null;
                const lineText = t('admin.orders.itemLineNote', {
                  name: previewName(item, locale),
                  note: item.note,
                });
                return (
                  <ClampedText
                    key={`${item.nameEn}-${index}`}
                    className={styles.itemNote}
                    showLabel={t('order.noteShowFull')}
                    hideLabel={t('order.noteHide')}
                  >
                    {lineText}
                  </ClampedText>
                );
              })}
            </span>
          ) : null}
        </div>
        <div className={styles.money}>
          {row.discountPiasters > 0 ? (
            <span className={styles.discount}>
              <span>{t('admin.orders.discount.saved')}</span>
              <span className={styles.discountAmount}>
                <PriceLabel piasters={row.discountPiasters} />
              </span>
              {row.promoCode ? (
                <span className={styles.discountCode}>
                  {t('admin.orders.discount.withCode', { code: row.promoCode })}
                </span>
              ) : null}
            </span>
          ) : null}
          <span className={styles.moneyTotal}>
            <span className={styles.total}>
              <PriceLabel piasters={row.totalPiasters} />
            </span>{' '}
            <Pill tone="neutral">{t(`admin.orders.payment.${row.paymentMethod}`)}</Pill>
          </span>
          <span className={styles.muted}>{t('admin.orders.totalBasis')}</span>
        </div>
      </div>

      {card.panel === 'assign' ? <AssignPanel card={card} /> : null}
      {card.panel === 'cancel' ? <CancelPanel card={card} /> : null}
      {card.panel === 'confirm' ? <ConfirmPanel card={card} /> : null}
      {card.panel === 'refuse' ? <RefusalPanel card={card} /> : null}

      <footer className={styles.actions}>
        <LinkButton variant="primary" href={telHref(row.customer.phone)}>
          {t('admin.orders.callCustomer')}
        </LinkButton>
        <OrderCardMenu
          row={row}
          steps={steps}
          panel={card.panel}
          onAssign={card.openAssign}
          onCancel={card.openCancel}
          onRefuse={card.openRefuse}
        />
      </footer>
    </article>
  );
}
