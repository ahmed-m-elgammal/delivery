'use client';

import { InsightCard, InsightLead } from '@/components/insight/Insight';
import { Button } from '@/components/ui/Button';
import { Pill } from '@/components/ui/Pill';
import { TextField } from '@/components/ui/TextField';
import { Toggle } from '@/components/ui/Toggle';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { EmptyState } from '@/components/ui/EmptyState';
import { formatCount } from '@/lib/format';
import { useI18n } from '@/i18n';
import { countNoun } from '../../../admin-ops/domain/counts-copy';
import {
  hasSizes,
  itemName,
  localName,
  lowestPrice,
} from '../../domain/menu';
import type { MenuState } from '../useMenu';
import { itemPlainKey, menuLead } from '../plain-menu';
import { MenuActionsBar } from './MenuActionsBar';
import styles from './menu.module.css';

export function MenuView({ state }: { state: MenuState }) {
  const { t, locale } = useI18n();
  const { page } = state;
  const first = page.total === 0 ? 0 : (page.page - 1) * page.size + 1;
  const last = first === 0 ? 0 : first + page.items.length - 1;
  const soldOut = page.items.filter((item) => !item.available).length;
  const lead = menuLead({ shown: page.items.length, soldOut }, { count: (value) => formatCount(value, locale), countNoun: (value, noun) => countNoun(t, locale, value, noun) });

  return (
    <div className={styles.page}>
      <header className={styles.header}>
        <p className={styles.subtitle}>{t('menu.subtitle')}</p>
      </header>

      <div className={styles.summary}>
        <InsightCard title={t('vendor.plain.menu.summaryTitle')}>
          <InsightLead lead={t(lead.key, lead.vars)} means={t('vendor.plain.menu.means')} />
        </InsightCard>
      </div>

      <div className={styles.toolbar}>
        <div className={styles.search}>
          <TextField
            label={t('menu.searchLabel')}
            placeholder={t('menu.searchPlaceholder')}
            type="search"
            value={state.query}
            onChange={(event) => state.setQuery(event.target.value)}
          />
        </div>
        <MenuActionsBar />
      </div>

      {state.stockFailed ? (
        <p className={styles.notice} role="alert">
          {t('menu.stockFailed')}
        </p>
      ) : null}

      <div className={styles.categories}>
        <button
          type="button"
          className={`${styles.category} ${state.categoryId === null ? styles.categoryActive : ''}`}
          aria-pressed={state.categoryId === null}
          onClick={() => state.setCategory(null)}
        >
          {t('menu.allCategories')}
        </button>
        {state.categories.map((category) => (
          <button
            key={category.id}
            type="button"
            className={`${styles.category} ${
              state.categoryId === category.id ? styles.categoryActive : ''
            }`}
            aria-pressed={state.categoryId === category.id}
            onClick={() => state.setCategory(category.id)}
          >
            {localName(category.nameAr, category.nameEn, locale)}
          </button>
        ))}
      </div>

      {state.status === 'error' ? (
        <div className={styles.list}>
          <EmptyState title={t('menu.loadFailedTitle')} hint={t('menu.loadFailedHint')} />
          <div className={styles.retry}>
            <Button variant="secondary" onClick={state.retry}>
              {t('menu.retry')}
            </Button>
          </div>
        </div>
      ) : state.status === 'loading' && page.items.length === 0 ? (
        <div className={styles.list}>
          <EmptyState title={t('menu.loading')} />
        </div>
      ) : page.total === 0 ? (
        <div className={styles.list}>
          <div className={styles.empty}>
            <span className={styles.emptyTitle}>
              {t(state.query === '' && state.categoryId === null ? 'menu.noItemsTitle' : 'menu.emptyTitle')}
            </span>
            <span>
              {t(state.query === '' && state.categoryId === null ? 'menu.noItemsHint' : 'menu.emptyHint')}
            </span>
          </div>
        </div>
      ) : (
        <>
          <div className={styles.list}>
            {page.items.map((item) => {
              const category = state.categories.find((entry) => entry.id === item.categoryId);
              const categoryName = category ? localName(category.nameAr, category.nameEn, locale) : '';
              const name = itemName(item, locale);
              return (
                <div
                  key={item.id}
                  className={`${styles.row} ${item.available ? '' : styles.rowOut}`}
                >
                  <div className={styles.itemText}>
                    <span className={styles.itemName}>{name}</span>
                    <span className={styles.itemMeta}>{categoryName}</span>
                    <span className={styles.itemPlain}>{t(itemPlainKey(item.available))}</span>
                    {item.needsPreparation ? null : (
                      <span className={styles.badges}>
                        <Pill tone="neutral">{t('menu.noPrep')}</Pill>
                      </span>
                    )}
                    {item.pendingEdit ? (
                      <span className={styles.badges}>
                        <Pill tone="neutral">{t('menu.pricePending')}</Pill>
                      </span>
                    ) : null}
                  </div>

                  <span className={styles.price}>
                    {hasSizes(item) ? <span className={styles.itemMeta}>{t('menu.from')}</span> : null}
                    <PriceLabel piasters={lowestPrice(item)} />
                  </span>

                  <div className={styles.rowToggle}>
                    {item.available ? null : <Pill tone="warning">{t('menu.out')}</Pill>}
                    <Toggle
                      checked={item.available}
                      label={item.available ? t('menu.available') : ''}
                      ariaLabel={`${t(item.available ? 'menu.available' : 'menu.out')}. ${t(
                        item.available ? 'menu.hintOn' : 'menu.hintOff',
                        { item: name },
                      )}`}
                      hint={t(item.available ? 'menu.hintOn' : 'menu.hintOff', { item: name })}
                      onChange={() => state.toggleItem(item.id)}
                    />
                  </div>
                </div>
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
            <div className={styles.pagerActions}>
              <Button variant="secondary" onClick={state.previousPage} disabled={page.page === 1}>
                {t('menu.previousPage')}
              </Button>
              <Button
                variant="secondary"
                onClick={state.nextPage}
                disabled={page.page >= page.pageCount || state.status === 'loading'}
              >
                {t('menu.nextPage')}
              </Button>
            </div>
          </div>
        </>
      )}
    </div>
  );
}
