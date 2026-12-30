'use client';

import { BidiText } from '@/components/ui/BidiText';
import { ClampedText } from '@/components/ui/ClampedText';
import { Button } from '@/components/ui/Button';
import { Pill } from '@/components/ui/Pill';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { IconClock, IconPhone } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import type { Locale } from '@/i18n/locale-choice';
import { formatClock, formatCount, formatCountdown, formatItemsLabel } from '@/lib/format';
import { useNow } from '../useNow';
import {
  cardActions,
  countdownTone,
  prepOverdueMinutes,
  waitsForRider,
  type CardAction,
} from '../../domain/card-view';
import { nextVendorStep, perUnitGrams } from '../../domain/order-card';
import type { VendorOrder, VendorStep } from '../../domain/types';
import styles from './orders.module.css';

interface OrderCardProps {
  order: VendorOrder;
  pending: boolean;
  /** Settings default used when the branch has no preparation time. */
  prepDefaultMinutes: number;
  /** Seconds left at which the countdown turns critical (half the alert window). */
  urgentSeconds: number;
  onAccept: (partId: string) => void;
  onReject: (partId: string) => void;
  onMarkReady: (partId: string) => void;
  onAdvance: (partId: string, step: VendorStep) => void;
  onCallRider: (partId: string) => void;
}

/** The label for each step the vendor itself can take (0058). */
const STEP_LABEL: Record<VendorStep, string> = {
  collected: 'order.markCollected',
  picked_up: 'order.markPickedUp',
  on_the_way: 'order.markOnTheWay',
  delivered: 'order.markDelivered',
};

/**
 * The amount a weighed line is for, in the reader's language: whole kilos as
 * kilos ("1 kg"), everything else in grams ("500 g"), the digits through the
 * shared formatter so Arabic reads Western ones like every other number on the
 * board. Null for a line sold by the piece, and for a payload from a server
 * without 0381.
 */
function weightLabel(
  grams: number | null,
  locale: Locale,
  t: (key: string, vars?: Record<string, string | number>) => string,
): string | null {
  if (grams === null || grams <= 0) return null;
  const wholeKilos = grams >= 1000 && grams % 1000 === 0;
  return wholeKilos
    ? t('order.lineKilograms', { value: formatCount(grams / 1000, locale) })
    : t('order.lineGrams', { value: formatCount(grams, locale) });
}

/** The chip a card wears when the plain status word would mislead. */
function statusChipKey(order: VendorOrder): string | null {
  if (order.statusCode === 'ready_for_pickup') return 'order.chipReadyForPickup';
  if (order.statusCode === 'picked_up') return 'order.chipPickedUp';
  if (order.statusCode === 'on_the_way') return 'order.chipOnTheWay';
  if (order.status === 'ready') return 'order.readyChip';
  return null;
}

export function OrderCard({
  order,
  pending,
  prepDefaultMinutes,
  urgentSeconds,
  onAccept,
  onReject,
  onMarkReady,
  onAdvance,
  onCallRider,
}: OrderCardProps) {
  const { t, locale } = useI18n();
  // The ticker lives in the card, not on the page: a card with a countdown
  // ticks every second, a card without one only every minute (the "assigned N
  // min ago" line), and the board and its columns never re-render on a timer.
  const now = useNow(order.acceptDeadlineAt ? 1000 : 60_000);
  const lines = order.lines.map((line, index) => ({
    key: `${line.nameEn}-${line.quantity}-${index}`,
    text: `${formatCount(line.quantity, locale)}× ${locale === 'ar' ? line.nameAr : line.nameEn}`,
    note: line.note ?? null,
    // what to put on the scale for ONE of them: the line already starts with
    // the count, so the total would read as that many at that weight (0381).
    // A line sold by the piece has no amount, and the card then says nothing
    // rather than "0 g".
    weight: weightLabel(perUnitGrams(line), locale, t),
  }));

  const secondsLeft =
    order.acceptDeadlineAt !== null
      ? Math.max(0, Math.round((Date.parse(order.acceptDeadlineAt) - now) / 1000))
      : null;
  const critical = countdownTone(secondsLeft, urgentSeconds) === 'critical';
  const prepOver = prepOverdueMinutes(order, now, prepDefaultMinutes);
  const step = nextVendorStep(order);
  const actions = cardActions(order, step);
  const chipKey = statusChipKey(order);
  const isPickup = order.fulfilment === 'pickup';
  // free text the customer typed: spaces at either end are noise, and a note
  // that is only spaces is no note at all (0233 sends null for one)
  const note = order.note?.trim() || null;

  const actionLabel = (action: CardAction): string => {
    if (action.kind === 'accept') return 'order.accept';
    if (action.kind === 'reject') return 'order.reject';
    if (action.kind === 'markReady') {
      return isPickup ? 'order.markReadyForPickup' : 'order.markReady';
    }
    if (action.kind === 'advance' && action.step) return STEP_LABEL[action.step];
    return 'order.callRider';
  };

  const run = (action: CardAction) => {
    if (action.kind === 'accept') onAccept(order.partId);
    else if (action.kind === 'reject') onReject(order.partId);
    else if (action.kind === 'markReady') onMarkReady(order.partId);
    else if (action.kind === 'advance' && action.step) onAdvance(order.partId, action.step);
    else if (action.kind === 'callRider') onCallRider(order.partId);
  };

  return (
    <article
      id={`order-${order.partId}`}
      className={styles.card}
      aria-label={t('order.number', { order: order.number })}
      tabIndex={-1}
    >
      <div className={styles.cardHeader}>
        <span>
          #{order.number} · {formatItemsLabel(order.itemCount, locale, t)} ·{' '}
          <PriceLabel piasters={order.totalPiasters} />
          <span className={styles.basis}>{t('order.totalBasis')}</span>
        </span>
        {chipKey ? (
          <Pill tone={order.status === 'out' ? 'primary' : 'success'}>{t(chipKey)}</Pill>
        ) : prepOver !== null ? (
          // cooking past its own prep time: the same escalation a new order gets,
          // because the vendor is the one who has to move it
          <Pill tone="warning">{t('order.overdueChip')}</Pill>
        ) : null}
      </div>

      <div className={styles.cardLines}>
        {lines.map((line) => (
          <span key={line.key} className={styles.line}>
            {/* the dish name is the vendor's own text: isolated, so a Latin name
                cannot reorder against the quantity beside it */}
            <BidiText>{line.text}</BidiText>
            {line.weight ? (
              // the amount a weighed line is for: the packer reads it here,
              // under the dish, before the customer's own words about it
              <span className={styles.lineWeight}>{line.weight}</span>
            ) : null}
            {line.note ? (
              // what the customer asked for on this line: free text, its own
              // run, clamped to two lines and opened by a tap so a phone can
              // still read the end of it
              <ClampedText className={styles.lineNote}>
                {line.note}
              </ClampedText>
            ) : null}
          </span>
        ))}
      </div>

      {note ? (
        // the customer's request for the whole order (0232). It is the line the
        // kitchen has to read before it cooks, so it sits with the dishes and
        // not at the bottom of the card with the timestamps.
        <p className={styles.note}>
          <span className={styles.noteLabel}>{t('order.note')}</span>
          <BidiText>{note}</BidiText>
        </p>
      ) : null}

      {order.scheduledFor ? (
        // a scheduled order says when it is for, above everything else on the
        // card: "confirm by 18:02" with no "for 19:00" anywhere is the line the
        // kitchen cannot work from (0352)
        <span className={styles.scheduledFor}>
          <IconClock size="sm" />{' '}
          {t('order.scheduledFor', {
            time: formatClock(order.scheduledFor, locale),
          })}
        </span>
      ) : null}

      <span className={styles.cardMeta}>
        {isPickup ? t('order.pickupAtBranch') : t('order.cashOnDelivery')} ·{' '}
        {/* the delivery address is free text and often Latin, so it is its own
            run: without this the house number lands in the wrong segment */}
        <BidiText>{locale === 'ar' ? order.areaAr : order.areaEn}</BidiText>
      </span>

      {order.customer && (order.customer.name || order.customer.phone) ? (
        <span className={styles.customerLine}>
          <BidiText>{order.customer.name}</BidiText>
          {order.customer.name && order.customer.phone ? ' · ' : ''}
          {order.customer.phone ? (
            <a
              className={styles.customerPhone}
              href={`tel:${order.customer.phone}`}
              aria-label={t('order.callCustomer', { phone: order.customer.phone })}
              dir="ltr"
            >
              {order.customer.phone}
            </a>
          ) : null}
        </span>
      ) : null}

      {secondsLeft !== null ? (
        <div className={styles.countdownBlock}>
          <span className={critical ? styles.countdownCritical : styles.countdown}>
            {formatCountdown(secondsLeft, locale)}
          </span>
          <span className={styles.countdownCaption}>{t('order.leftToAccept')}</span>
          {critical ? (
            // the one announcement the board makes: the countdown is the only
            // escalation, so a screen reader hears it here, once
            <span className="visually-hidden" role="status">
              {t('order.runningOut', { order: order.number })}
            </span>
          ) : null}
        </div>
      ) : null}

      {waitsForRider(order) ? (
        // the same guard as the button, from the same predicate: this line is
        // only true where a platform rider is actually coming
        <span className={styles.cardMeta}>{t('order.noPrep')}</span>
      ) : null}

      {order.status === 'preparing' && order.acceptedAt && order.needsPreparation !== false ? (
        <span className={styles.cardMeta}>
          {t('order.acceptedAt', {
            time: formatClock(order.acceptedAt, locale),
            minutes: formatCount(order.prepMinutes ?? prepDefaultMinutes, locale),
          })}
        </span>
      ) : null}

      {order.status === 'ready' && !isPickup && step === null ? (
        <span className={styles.riderLine}>
          <IconClock size="sm" />
          {order.rider
            ? `${t('order.rider', {
                name: locale === 'ar' ? order.rider.nameAr : order.rider.nameEn,
              })} · ${t('order.riderAssigned', {
                minutes: formatCount(
                  Math.max(0, Math.round((now - Date.parse(order.rider.assignedAt)) / 60000)),
                  locale,
                ),
              })}`
            : t('order.riderUnassigned')}
        </span>
      ) : null}

      {actions.length > 0 ? (
        <div className={styles.actions}>
          {actions.map((action) => (
            <Button
              key={action.kind}
              variant={action.variant}
              disabled={pending}
              onClick={() => run(action)}
            >
              {action.kind === 'callRider' ? <IconPhone size="sm" /> : null}
              {t(actionLabel(action))}
            </Button>
          ))}
        </div>
      ) : null}
    </article>
  );
}
