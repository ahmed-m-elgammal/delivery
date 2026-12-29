'use client';

import { BidiText } from '@/components/ui/BidiText';
import { useId } from 'react';
import { Pill } from '@/components/ui/Pill';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { itemPhotoBaseUrl } from '@/features/menu/data';
import { itemPhotoThumbUrl } from '@/features/menu/domain/item-photo';
import { hasSizes, itemName, lowestPrice, type MenuItem } from '@/features/menu/domain/menu';
import { canDrag } from '../../domain/board';
import styles from './board.module.css';

/**
 * One item on the board. Three targets, each with one job: the body opens the
 * item sheet, the handle starts the drag, and the actions button holds the
 * keyboard path (move, edit, remove). A card whose change is already waiting
 * has no handle: the database keeps one pending row per item and the vendor
 * cannot withdraw it, so offering a second gesture would only fail.
 */
export function BoardCard({
  item,
  pendingLabel,
  dragging,
  onOpen,
  onActions,
  onPress,
  onMove,
  onEnd,
}: {
  item: MenuItem;
  pendingLabel: string | null;
  dragging: boolean;
  onOpen: (item: MenuItem) => void;
  onActions: (item: MenuItem) => void;
  onPress: (item: MenuItem, event: React.PointerEvent) => void;
  onMove: (event: React.PointerEvent) => void;
  onEnd: (event: React.PointerEvent) => void;
}) {
  const { t, locale } = useI18n();
  const name = itemName(item, locale);
  // sold by the kilo: the kilo price is the figure, the variants are anchors
  const weighed = item.soldByWeight === true && item.pricePerKgPiasters != null;
  const hintId = useId();
  // the item's own picture, at the address a customer's phone reads. No picture
  // draws nothing here: a card without one is how the vendor sees what is left
  // to photograph.
  // the 256 px thumbnail, not the 1200 px picture: this slot is 48 CSS px
  const photo = itemPhotoThumbUrl(item.imageKey, itemPhotoBaseUrl);
  return (
    <article className={`${styles.card} ${dragging ? styles.cardLifted : ''}`}>
      {photo === null ? null : (
        // The card is 48 CSS px and the picture is 1200: decoding is cheap once
        // it is here, but the bytes are not, so a board of forty cards must not
        // fetch forty photos before the vendor can see their own menu. Lazy
        // defers the ones below the fold; the explicit box reserves the space
        // so a late photo does not shift the card.
        <img
          className={styles.cardPhoto}
          src={photo}
          alt=""
          width={48}
          height={48}
          loading="lazy"
          decoding="async"
        />
      )}
      <button type="button" className={styles.cardBody} onClick={() => onOpen(item)} aria-describedby={hintId}>
        <BidiText className={styles.cardName}>{name}</BidiText>
        <span className={styles.cardMeta}>
          {weighed ? (
            // a weighed item's variant row is priced zero on purpose: the kilo
            // price is the money, so the card shows that and never the size
            // price. Without this the shop read 0 EGP for the rice it had just
            // priced at 45 a kilo.
            <>
              <PriceLabel piasters={item.pricePerKgPiasters ?? 0} />
              <span className={styles.cardSizes}> {t('menu.perKg')}</span>
            </>
          ) : (
            <>
              {hasSizes(item) ? (
                <span className={styles.cardSizes}>{t('menu.from')} </span>
              ) : null}
              <PriceLabel piasters={lowestPrice(item)} />
            </>
          )}
        </span>
        <span className={styles.cardPills}>
          {item.available ? null : <Pill tone="warning">{t('menu.out')}</Pill>}
          {item.needsPreparation ? null : <Pill tone="neutral">{t('menu.noPrep')}</Pill>}
          {pendingLabel ? <Pill tone="primary">{pendingLabel}</Pill> : null}
        </span>
      </button>
      <div className={styles.cardSide}>
        <button
          type="button"
          className={styles.actions}
          aria-label={t('menuBoard.actions', { item: name })}
          onClick={() => onActions(item)}
        >
          <span aria-hidden="true">⋯</span>
        </button>
        {canDrag(item) ? (
          <button
            type="button"
            className={styles.handle}
            aria-label={t('menuBoard.dragHandle', { item: name })}
            aria-describedby={hintId}
            onPointerDown={(event) => onPress(item, event)}
            onPointerMove={onMove}
            onPointerUp={onEnd}
            onPointerCancel={onEnd}
          >
            <svg viewBox="0 0 16 16" width="16" height="16" aria-hidden="true">
              <circle cx="6" cy="4" r="1.4" />
              <circle cx="10" cy="4" r="1.4" />
              <circle cx="6" cy="8" r="1.4" />
              <circle cx="10" cy="8" r="1.4" />
              <circle cx="6" cy="12" r="1.4" />
              <circle cx="10" cy="12" r="1.4" />
            </svg>
          </button>
        ) : null}
      </div>
      <span className={styles.srOnly} id={hintId}>
        {t('menuBoard.dragHint', { item: name })}
      </span>
    </article>
  );
}
