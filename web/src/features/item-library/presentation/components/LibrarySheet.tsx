'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { Sheet } from '@/components/ui/Sheet';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import type { ItemLibraryState } from '../useItemLibrary';
import { LibraryCard } from './LibraryCard';
import { LibraryChips } from './LibraryChips';
import styles from './library.module.css';

/**
 * The item library, opened from inside the shop's own menu. A shopkeeper opens
 * it because he wants a product on his menu, so it is a sheet over the board he
 * was already looking at and not a screen of its own: closing it puts him back
 * exactly where he was, with his own columns still there.
 *
 * What it does, in the order a thumb reaches it: a search box, the shelves, then
 * the products. The search box is a search box and not a filter: nothing is sent
 * until three letters are in it, and the line under it says so, because a phone
 * keyboard with an Arabic layout sends a letter per tap and a request per letter
 * would spend a vendor's patience and a database's day on nothing.
 *
 * A page is 24 cards. The next page arrives under the last one, so the shop
 * keeps its place in the list; the button is the only way to ask, and it is not
 * drawn when there is nothing behind it.
 */
export function LibrarySheet({ state }: { state: ItemLibraryState }) {
  const { t } = useI18n();
  const nothingYet = state.status === 'loading';

  return (
    <Sheet title={t('library.title')} description={t('library.hint')} onClose={state.closeLibrary}>
      <div className={styles.page}>
        <TextField
          label={t('library.searchLabel')}
          placeholder={t('library.searchPlaceholder')}
          type="search"
          inputMode="search"
          value={state.query}
          onChange={(event) => state.setQuery(event.target.value)}
        />
        {state.tooShort ? (
          <p className={styles.gate} role="status">
            {t('library.minLetters')}
          </p>
        ) : null}

        <LibraryChips sections={state.sections} chosen={state.sectionId} onChoose={state.chooseSection} />

        {state.notAllowed ? (
          <EmptyState title={t('library.notAllowedTitle')} hint={t('library.notAllowedHint')} />
        ) : state.status === 'error' ? (
          <>
            <EmptyState title={t('library.loadFailedTitle')} hint={t('library.loadFailedHint')} />
            <Button variant="secondary" onClick={state.retry}>
              {t('menu.retry')}
            </Button>
          </>
        ) : nothingYet ? (
          <EmptyState title={t('library.loading')} />
        ) : state.products.length === 0 ? (
          <EmptyState title={t('library.emptyTitle')} hint={t('library.emptyHint')} />
        ) : (
          <div className={styles.grid}>
            {state.products.map((product) => (
              <LibraryCard key={product.id} product={product} state={state} />
            ))}
          </div>
        )}

        {state.more && !nothingYet && !state.notAllowed && !state.tooShort ? (
          <div className={styles.moreRow}>
            <Button variant="secondary" onClick={state.loadMore} disabled={state.loadingMore}>
              {state.loadingMore ? t('library.loadingMore') : t('library.more')}
            </Button>
          </div>
        ) : null}
      </div>
    </Sheet>
  );
}

/**
 * The way in, next to the menu's own add buttons: a shop that is adding an item
 * either types it himself or takes one that already exists.
 */
export function LibraryOpenButton({ onOpen }: { onOpen: () => void }) {
  const { t } = useI18n();
  return (
    <Button variant="secondary" onClick={onOpen}>
      {t('library.open')}
    </Button>
  );
}
