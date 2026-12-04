'use client';

import Link from 'next/link';
import { Button } from '@/components/ui/Button';
import { Pill } from '@/components/ui/Pill';
import { TextField } from '@/components/ui/TextField';
import { Toggle } from '@/components/ui/Toggle';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { formatCount, formatPlural } from '@/lib/format';
import { useI18n } from '@/i18n';
import { MENU_CATEGORIES, MENU_PAGE_SIZE } from '../../domain/menu';
import type { MenuState } from '../useMenu';
import styles from './menu.module.css';

export function MenuView({ state }: { state: MenuState }) {
  const { t, locale } = useI18n();
  const { page } = state;
  const first = page.total === 0 ? 0 : (page.page - 1) * MENU_PAGE_SIZE + 1;
  const last = first === 0 ? 0 : first + page.items.length - 1;

  return (
    <div className={styles.page}>
      <header className={styles.header}>
        <p className={styles.subtitle}>{t('menu.subtitle')}</p>
      </header>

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
        <Link href="/menu/import/" className={styles.importLink}>
          {t('menu.importLink')}
        </Link>
        <Link href="/menu/photo/" className={styles.importLink}>
          {t('menu.photoLink')}
        </Link>
        <Link href="/menu/edit/" className={styles.importLink}>
          {t('menu.quickLink')}
        </Link>
      </div>

      <span className={styles.countLine}>
        {formatPlural(state.outOfStockCount, locale, t, {
          one: 'menu.out.one',
          two: 'menu.out.two',
          few: 'menu.out.few',
          many: 'menu.out.many',
        })}
      </span>

      <div className={styles.categories}>
        <button
          type="button"
          className={`${styles.category} ${state.categoryId === null ? styles.categoryActive : ''}`}
          aria-pressed={state.categoryId === null}
          onClick={() => state.setCategory(null)}
        >
          {t('menu.allCategories')}
        </button>
        {MENU_CATEGORIES.map((category) => (
          <button
            key={category.id}
            type="button"
            className={`${styles.category} ${
              state.categoryId === category.id ? styles.categoryActive : ''
            }`}
            aria-pressed={state.categoryId === category.id}
            onClick={() => state.setCategory(category.id)}
          >
            {locale === 'ar' ? category.nameAr : category.nameEn}
          </button>
        ))}
      </div>

      {page.total === 0 ? (
        <div className={styles.list}>
          <div className={styles.empty}>
            <span className={styles.emptyTitle}>{t('menu.emptyTitle')}</span>
            <span>{t('menu.emptyHint')}</span>
          </div>
        </div>
      ) : (
        <>
          <div className={styles.list}>
            {page.items.map((item) => {
              const category = MENU_CATEGORIES.find((entry) => entry.id === item.categoryId);
              const categoryName = category
                ? locale === 'ar'
                  ? category.nameAr
                  : category.nameEn
                : '';
              return (
                <div
                  key={item.id}
                  className={`${styles.row} ${item.available ? '' : styles.rowOut}`}
                >
                  <div className={styles.itemText}>
                    <span className={styles.itemName}>
                      {locale === 'ar' ? item.nameAr : item.nameEn}
                    </span>
                    <span className={styles.itemMeta}>{categoryName}</span>
                  </div>

                  <span className={styles.price}>
                    <PriceLabel piasters={item.pricePiasters} />
                  </span>

                  <div className={styles.rowToggle}>
                    {item.available ? null : <Pill tone="warning">{t('menu.out')}</Pill>}
                    <Toggle
                      checked={item.available}
                      label={t('menu.available')}
                      hint={t(item.available ? 'menu.hintOn' : 'menu.hintOff', {
                        item: locale === 'ar' ? item.nameAr : item.nameEn,
                      })}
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
                total: formatCount(page.total, locale),
              })}
            </span>
            <div className={styles.pagerActions}>
              <Button variant="secondary" onClick={state.previousPage} disabled={page.page === 1}>
                {t('menu.previousPage')}
              </Button>
              <Button
                variant="secondary"
                onClick={state.nextPage}
                disabled={page.page >= page.pageCount}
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
