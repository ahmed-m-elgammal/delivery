'use client';

import { BidiText } from '@/components/ui/BidiText';
import { Pill } from '@/components/ui/Pill';
import { countNoun } from '../../../admin-ops/domain/counts-copy';
import { useI18n } from '@/i18n';
import { localName } from '@/features/menu/domain/menu';
import type { MenuCategory, MenuItem } from '@/features/menu/domain/menu';
import { waitingCountText } from '../../domain/boardCounts';
import { BoardCard } from './BoardCard';
import styles from './board.module.css';

/**
 * One category: its header, its cards, and its empty state. The whole section
 * is the drop target, header included, so a long section can still be reached
 * by dropping on the name at the top.
 */
export function BoardSection({
  category,
  items,
  moreCount,
  dropTarget,
  dropLabel,
  draggingId,
  onShowMore,
  card,
}: {
  category: MenuCategory | null;
  items: MenuItem[];
  moreCount: number;
  /** True when a carried item may be dropped here. */
  dropTarget: boolean;
  dropLabel: string | null;
  draggingId: string | null;
  onShowMore: () => void;
  card: {
    pendingLabel: (item: MenuItem) => string | null;
    onOpen: (item: MenuItem) => void;
    onActions: (item: MenuItem) => void;
    onPress: (item: MenuItem, event: React.PointerEvent) => void;
    onMove: (event: React.PointerEvent) => void;
    onEnd: (event: React.PointerEvent) => void;
  };
}) {
  const { t, locale } = useI18n();
  const title = category ? localName(category.nameAr, category.nameEn, locale) : t('menuBoard.noSection');
  const waiting = items.filter((item) => item.pendingEdit).length;
  return (
    <section
      className={`${styles.section} ${dropTarget ? styles.sectionTarget : ''}`}
      data-drop-category={category && dropTarget ? category.id : undefined}
      aria-label={title}
    >
      <header className={styles.sectionHead}>
        <h2 className={styles.sectionName}>
          <BidiText>{title}</BidiText>
        </h2>
        <span className={styles.sectionCount}>{countNoun(t, locale, items.length, 'item')}</span>
        {waiting > 0 ? <Pill tone="primary">{waitingCountText(t, locale, waiting)}</Pill> : null}
        {dropLabel ? <span className={styles.dropChip}>{dropLabel}</span> : null}
      </header>
      <div className={styles.sectionBody}>
        {items.map((item) => (
          <BoardCard
            key={item.id}
            item={item}
            pendingLabel={card.pendingLabel(item)}
            dragging={draggingId === item.id}
            onOpen={card.onOpen}
            onActions={card.onActions}
            onPress={card.onPress}
            onMove={card.onMove}
            onEnd={card.onEnd}
          />
        ))}
        {items.length === 0 ? (
          <div className={`${styles.empty} ${dropTarget ? styles.emptyTarget : ''}`}>
            <span className={styles.emptyTitle}>
              {category ? t('menuBoard.emptySection', { category: title }) : t('menuBoard.emptyLoose')}
            </span>
            {dropTarget ? <span className={styles.emptyHint}>{t('menuBoard.emptyDrop')}</span> : null}
          </div>
        ) : null}
        {moreCount > 0 ? (
          <button type="button" className={styles.more} onClick={onShowMore}>
            {t('menuBoard.showMore')}
          </button>
        ) : null}
      </div>
    </section>
  );
}
