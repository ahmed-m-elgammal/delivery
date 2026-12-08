'use client';

import { Fragment, useEffect, useRef, type KeyboardEvent } from 'react';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { Pill } from '@/components/ui/Pill';
import { TextField } from '@/components/ui/TextField';
import { Toggle } from '@/components/ui/Toggle';
import { formatCount, formatPlural, toLocaleDigits } from '@/lib/format';
import { useI18n } from '@/i18n';
import { countNoun } from '../../../admin-ops/domain/counts-copy';
import { MENU_PAGE_SIZE, hasSizes, itemName, variantLabel } from '@/features/menu/domain/menu';
import { checkPrice, priceInputText } from '../../domain/quickEdit';
import { parsePricePiasters } from '@/features/menu-import/domain/importRows';
import { ItemDetailsPanel } from './ItemDetailsPanel';
import type { QuickEditState, SaveOutcome } from '../useQuickEdit';
import styles from './quick-edit.module.css';

export function QuickEditView({ state }: { state: QuickEditState }) {
  const { t, locale } = useI18n();
  const listRef = useRef<HTMLDivElement>(null);
  const focusFirstOnPage = useRef(false);
  const { page, changes } = state;
  const outcomeText = saveOutcomeKey(state.outcome);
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

      {state.details.outcome ? (
        <p className={styles.hint} role="status">
          {t(`details.${state.details.outcome}`)}
        </p>
      ) : null}

      <div className={styles.list} ref={listRef}>
        {state.status === 'error' ? (
          <>
            <EmptyState title={t('menu.loadFailedTitle')} hint={t('menu.loadFailedHint')} />
            <div className={styles.retry}>
              <Button variant="secondary" onClick={state.retry}>
                {t('menu.retry')}
              </Button>
            </div>
          </>
        ) : state.status === 'loading' && page.items.length === 0 ? (
          <EmptyState title={t('menu.loading')} />
        ) : page.total === 0 ? (
          <EmptyState
            title={t(state.query === '' ? 'menu.noItemsTitle' : 'menu.emptyTitle')}
            hint={t(state.query === '' ? 'menu.noItemsHint' : 'menu.emptyHint')}
          />
        ) : null}
        {page.items.map((item) => {
          const name = itemName(item, locale);
          return (
            <Fragment key={item.id}>
            <div
              className={`${styles.row} ${changed.has(item.id) ? styles.rowChanged : ''}`}
            >
              <div className={styles.itemText}>
                <span className={styles.itemName}>{name}</span>
                <Button variant="secondary" onClick={() => state.details.open(item)} disabled={item.pendingEdit}>
                  {t('details.edit')}
                </Button>
                {item.needsPreparation ? null : (
                  <span className={styles.badges}>
                    <Pill tone="neutral">{t('menu.noPrep')}</Pill>
                  </span>
                )}
                {item.available && !item.pendingEdit ? null : (
                  <span className={styles.badges}>
                    {item.available ? null : <Pill tone="warning">{t('menu.out')}</Pill>}
                    {item.pendingEdit ? <Pill tone="neutral">{t('menu.pricePending')}</Pill> : null}
                  </span>
                )}
              </div>
              <div className={`${styles.priceCell} ${locale === 'ar' ? styles.priceCellRtl : ''}`}>
                {item.variants.map((variant) => {
                  const draft = state.drafts[variant.id];
                  const invalid = draft !== undefined && !checkPrice(draft, parsePricePiasters).ok;
                  const size = hasSizes(item) ? variantLabel(variant, locale) : '';
                  return (
                    <TextField
                      key={variant.id}
                      label={`${size === '' ? t('quick.priceLabel') : size} (${t('common.egp')})`}
                      inputMode="decimal"
                      dir="ltr"
                      data-price=""
                      disabled={item.pendingEdit}
                      value={draft ?? toLocaleDigits(priceInputText(variant.pricePiasters), locale)}
                      error={invalid ? t('quick.priceError') : null}
                      onChange={(event) => state.editPrice(variant.id, event.target.value)}
                      onKeyDown={(event) => onKeyDown(event, variant.id)}
                      onFocus={(event) => event.currentTarget.select()}
                    />
                  );
                })}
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
            {state.details.editing?.id === item.id ? (
              <div className={styles.detailsSlot}>
                <ItemDetailsPanel details={state.details} />
              </div>
            ) : null}
            </Fragment>
          );
        })}
      </div>

      <div className={styles.pager}>
        <span className={styles.countLine}>
          {t('menu.showing', {
            first: formatCount(first, locale),
            last: formatCount(last, locale),
            total: countNoun(t, locale, page.total, 'item'),
          })}
        </span>
        <div className={styles.actions}>
          <Button variant="secondary" onClick={state.previousPage} disabled={page.page === 1}>
            {t('menu.previousPage')}
          </Button>
          <Button variant="secondary" onClick={state.nextPage} disabled={page.page >= page.pageCount || state.status === 'loading'}>
            {t('menu.nextPage')}
          </Button>
        </div>
      </div>

      <div className={styles.saveBar}>
        <span className={styles.saveText}>
          {outcomeText
            ? t(outcomeText)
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
          <Button variant="secondary" onClick={state.discard} disabled={(changes.total === 0 && badDrafts === 0) || state.saving}>
            {t('quick.discard')}
          </Button>
          <Button onClick={state.save} disabled={changes.total === 0 || badDrafts > 0 || state.saving}>
            {t('quick.save')}
          </Button>
        </div>
      </div>
      <p className={styles.hint}>{t('quick.keys')}</p>
    </div>
  );
}

function saveOutcomeKey(outcome: SaveOutcome | null): string | null {
  if (!outcome) return null;
  if (outcome.kind === 'failed') return 'quick.saveFailed';
  if (outcome.kind === 'alreadyPending') return 'quick.alreadyPending';
  if (outcome.stock > 0 && outcome.prices > 0) return 'quick.savedBoth';
  return outcome.prices > 0 ? 'quick.savedPrices' : 'quick.savedStock';
}
