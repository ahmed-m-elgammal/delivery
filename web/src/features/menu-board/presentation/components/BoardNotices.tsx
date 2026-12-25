'use client';

import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import { itemName, localName } from '@/features/menu/domain/menu';
import { priceChangesText } from '../../domain/boardCounts';
import type { MenuBoardState } from '../useMenuBoard';
import styles from './board.module.css';

/**
 * What the grid says back: what the last add came to, what a drag came to, what
 * the price list sent, and one live line for a screen reader. Kept out of the
 * grid itself so the columns stay columns.
 */
export function BoardNotices({ state }: { state: MenuBoardState }) {
  const { t, locale } = useI18n();
  const dragging = state.drag;
  const outcome = state.outcome;
  const add = state.addNotice;

  const draggedName = dragging ? itemName(dragging.item, locale) : '';
  const liveText = dragging
    ? t('menuBoard.dragStarted', { item: draggedName })
    : outcome?.kind === 'queuedMove'
      ? t('menuBoard.queued', {
          item: itemName(outcome.item, locale),
          category: localName(outcome.to.nameAr, outcome.to.nameEn, locale),
        })
      : outcome?.kind === 'queuedChange'
        ? t('menuBoard.queuedChange', { item: itemName(outcome.item, locale) })
        : '';

  const addText =
    add === null
      ? ''
      : add.kind === 'columnAdded'
        ? t('menuBoard.columnAdded', { column: localName(add.nameAr, add.nameEn, locale) })
        : add.kind === 'renamed'
          ? t('menuBoard.renamed', { category: localName(add.nameAr, add.nameEn, locale) })
          : add.kind === 'columnRemovalQueued'
            ? t('menuBoard.removeColumnQueued', { category: localName(add.nameAr, add.nameEn, locale) })
          : add.kind === 'itemQueued'
            ? t('menuBoard.itemQueued', {
                item: localName(add.nameAr, add.nameEn, locale),
                column: localName(add.columnAr, add.columnEn, locale),
              })
            : t(`import.writeError.${add.code}`);

  const alert =
    outcome?.kind === 'failed'
      ? {
          text: t('menuBoard.failed', {
            item: itemName(outcome.item, locale),
            from: outcome.from ? localName(outcome.from.nameAr, outcome.from.nameEn, locale) : '',
          }),
          retry: true,
        }
      : outcome?.kind === 'notAllowed'
        ? { text: t('menuBoard.notAllowed'), retry: false }
        : outcome?.kind === 'alreadyPending'
          ? { text: t('details.alreadyPending'), retry: false }
          : null;

  return (
    <>
      <p className={styles.srOnly} aria-live="polite" role="status">
        {liveText}
      </p>

      {add ? (
        <div className={styles.notice} role="status" aria-live="polite">
          <span>
            {addText}
            {add.kind === 'itemQueued' && add.alreadyThere > 0 ? ` ${t('menuBoard.itemAlreadyThere')}` : ''}
          </span>
          <Button variant="ghost" onClick={state.dismissAddNotice}>
            {t('menuBoard.dismiss')}
          </Button>
        </div>
      ) : null}

      {outcome?.kind === 'queuedChange' ? (
        // a rename, a new price or a new category queued from the item sheet: said
        // out loud, not only in the live region, because the sheet closes on send
        // and the card's waiting pill is the only other sign it worked
        <div className={styles.notice} role="status" aria-live="polite">
          <span>{t('menuBoard.queuedChange', { item: itemName(outcome.item, locale) })}</span>
          <Button variant="ghost" onClick={state.dismissOutcome}>
            {t('menuBoard.dismiss')}
          </Button>
        </div>
      ) : null}

      {outcome?.kind === 'nothing' ? (
        <div className={styles.notice} role="status" aria-live="polite">
          <span>{t('menuBoard.nothingMoved')}</span>
          <Button variant="ghost" onClick={state.dismissOutcome}>
            {t('menuBoard.dismiss')}
          </Button>
        </div>
      ) : null}

      {outcome?.kind === 'queuedPrices' ? (
        <div className={styles.notice} role="status" aria-live="polite">
          <span>
            {outcome.failed
              ? t('menuBoard.pricesQueuedFailed')
              : priceChangesText(t, locale, outcome.count)}
          </span>
          <Button variant="ghost" onClick={state.dismissOutcome}>
            {t('menuBoard.dismiss')}
          </Button>
        </div>
      ) : null}

      {alert ? (
        <div className={styles.alert} role="alert">
          <span>{alert.text}</span>
          {alert.retry ? (
            <Button variant="secondary" onClick={state.dismissOutcome}>
              {t('menuBoard.tryAgain')}
            </Button>
          ) : null}
        </div>
      ) : null}
    </>
  );
}
