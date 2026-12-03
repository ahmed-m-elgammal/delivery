'use client';

import { useEffect, useRef, type KeyboardEvent } from 'react';
import { Button } from '@/components/ui/Button';
import { Pill } from '@/components/ui/Pill';
import { TextField } from '@/components/ui/TextField';
import { Toggle } from '@/components/ui/Toggle';
import { formatCount, formatPlural, toLocaleDigits } from '@/lib/format';
import { useI18n } from '@/i18n';
import { MENU_CATEGORIES, MENU_PAGE_SIZE } from '@/features/menu/domain/menu';
import { checkPrice, priceInputText } from '../../domain/quickEdit';
import { parsePricePiasters } from '@/features/menu-import/domain/importRows';
import type { QuickEditState } from '../useQuickEdit';
import styles from './quick-edit.module.css';

export function QuickEditView({ state }: { state: QuickEditState }) {
  const { t, locale } = useI18n();
  const listRef = useRef<HTMLDivElement>(null);
  const focusFirstOnPage = useRef(false);
  const { page, changes } = state;
  const first = page.total === 0 ? 0 : (page.page - 1) * MENU_PAGE_SIZE + 1;
  const last = first === 0 ? 0 : first + page.items.length - 1;
  const badDrafts = Object.entries(state.drafts).filter(
    ([, text]) => !checkPrice(text, parsePricePiasters).ok,
  ).length;
  const changed = new Set([...changes.priceIds, ...changes.stockIds]);

  // after Enter pages forward, the first price box of the new page takes focus
  useEffect(() => {
    if (!focusFirstOnPage.current) return;
    focusFirstOnPage.current = false;
    listRef.current?.querySelector<HTMLInputElement>('input[data-price]')?.focus();
  }, [page.page]);

  // Enter moves down to the next price box, so a whole column is typed without the mouse
  const onKeyDown = (event: KeyboardEvent<HTMLInputElement>, id: string) => {
    if (event.key === 'Escape') {
      state.resetPrice(id);
      return;
    }
    if (event.key !== 'Enter') return;
    event.preventDefault();
    const boxes = Array.from(listRef.current?.querySelectorAll<HTMLInputElement>('input[data-price]') ?? []);
    const index = boxes.indexOf(event.currentTarget);
    const next = boxes[index + 1];
    if (next) {
      next.focus();
    } else if (page.page < page.pageCount) {
      focusFirstOnPage.current = true;
      state.nextPage();
    }
  };

  return (
    <div className={styles.page}>
      <p className={styles.hint}>{t('quick.subtitle')}</p>
      <div className={styles.search}>
        <TextField
          label={t('menu.searchLabel')}
          placeholder={t('menu.searchPlaceholder')}
          type="search"
          value={state.query}
          onChange={(event) => state.setQuery(event.target.value)}
        />
      </div>

      <div className={styles.list} ref={listRef}>
        {page.items.map((item) => {
          const category = MENU_CATEGORIES.find((entry) => entry.id === item.categoryId);
          const name = locale === 'ar' ? item.nameAr : item.nameEn;
          const draft = state.drafts[item.id];
          const invalid = draft !== undefined && !checkPrice(draft, parsePricePiasters).ok;
          return (
            <div
              key={item.id}
              className={`${styles.row} ${changed.has(item.id) ? styles.rowChanged : ''}`}
            >
              <div className={styles.itemText}>
                <span className={styles.itemName}>{name}</span>
                <span className={styles.itemMeta}>
                  {category ? (locale === 'ar' ? category.nameAr : category.nameEn) : ''}
                </span>
                {item.available ? null : <Pill tone="warning">{t('menu.out')}</Pill>}
              </div>
              <div className={styles.priceCell}>
                <TextField
                  label={`${t('quick.priceLabel')} (${t('common.egp')})`}
                  inputMode="decimal"
                  dir="ltr"
                  data-price=""
                  value={draft ?? toLocaleDigits(priceInputText(item.pricePiasters), locale)}
                  style={{ textAlign: locale === 'ar' ? 'right' : 'left' }}
                  error={invalid ? t('quick.priceError') : null}
                  onChange={(event) => state.editPrice(item.id, event.target.value)}
                  onKeyDown={(event) => onKeyDown(event, item.id)}
                  onFocus={(event) => event.currentTarget.select()}
                />
              </div>
              <div className={styles.stockCell}>
                <Toggle
                  checked={item.available}
                  label={t('menu.available')}
                  hint={t(item.available ? 'menu.hintOn' : 'menu.hintOff', { item: name })}
                  onChange={() => state.toggleItem(item.id)}
                />
              </div>
            </div>
          );
        })}
        {page.total === 0 ? (
          <div className={styles.empty}>
            <span className={styles.emptyTitle}>{t('menu.emptyTitle')}</span>
            <span>{t('menu.emptyHint')}</span>
          </div>
        ) : null}
      </div>

      <div className={styles.pager}>
        <span className={styles.countLine}>
          {t('menu.showing', {
            first: formatCount(first, locale),
            last: formatCount(last, locale),
            total: formatCount(page.total, locale),
          })}
        </span>
        <div className={styles.actions}>
          <Button variant="secondary" onClick={state.previousPage} disabled={page.page === 1}>
            {t('menu.previousPage')}
          </Button>
          <Button variant="secondary" onClick={state.nextPage} disabled={page.page >= page.pageCount}>
            {t('menu.nextPage')}
          </Button>
        </div>
      </div>

      <div className={styles.saveBar}>
        <span className={styles.saveText}>
          {state.justSaved
            ? t('quick.saved')
            : badDrafts > 0
              ? t('quick.fixPrices')
              : changes.total === 0
                ? t('quick.noChanges')
                : formatPlural(changes.total, locale, t, {
                    one: 'quick.changes.one',
                    two: 'quick.changes.two',
                    few: 'quick.changes.few',
                    many: 'quick.changes.many',
                  })}
        </span>
        <div className={styles.actions}>
          <Button variant="secondary" onClick={state.discard} disabled={changes.total === 0 && badDrafts === 0}>
            {t('quick.discard')}
          </Button>
          <Button onClick={state.save} disabled={changes.total === 0 || badDrafts > 0}>
            {t('quick.save')}
          </Button>
        </div>
      </div>
      <p className={styles.hint}>{t('quick.keys')}</p>
    </div>
  );
}
