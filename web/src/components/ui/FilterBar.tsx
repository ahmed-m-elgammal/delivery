'use client';

import { useId, useState, type ReactNode } from 'react';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import { Button } from './Button';
import { TextField } from './TextField';
import { foldedActiveCount, splitChips, type FilterChip } from './filter-bar-model';
import styles from './filter-bar.module.css';

export interface FilterBarProps {
  /** The text search: always on the bar. */
  search: {
    label: string;
    placeholder: string;
    value: string;
    maxLength?: number;
    onChange: (value: string) => void;
  };
  /** The filters that stay in view. */
  primary: FilterChip[];
  primaryLabel: string;
  /** How many primary chips fit before the rest fold away. */
  visiblePrimary?: number;
  /** Filters that live behind the more control. */
  secondary?: FilterChip[];
  secondaryLabel: string;
  /** Controls behind the more control, such as a day range. */
  moreExtras?: ReactNode;
  /** Anything folded and on besides the chips (a day range), counted on the control. */
  extraFolded?: boolean;
  /** A clear control or a match count, at the end of the bar. */
  trailing?: ReactNode;
}

/**
 * One filter bar for every screen that filters a list: the search and the
 * filters people reach for stay in view, the rest wait behind "more filters",
 * and the control carries the count of what is on while it is folded away.
 */
export function FilterBar({
  search,
  primary,
  primaryLabel,
  visiblePrimary = 8,
  secondary = [],
  secondaryLabel,
  moreExtras,
  extraFolded = false,
  trailing,
}: FilterBarProps) {
  const { t, locale } = useI18n();
  const [open, setOpen] = useState(false);
  const panelId = useId();
  const { shown, folded } = splitChips(primary, visiblePrimary);
  const hidden = [...folded, ...secondary];
  const hasMore = hidden.length > 0 || Boolean(moreExtras);
  const hiddenOn = foldedActiveCount(hidden) + (extraFolded ? 1 : 0);
  const chip = (item: FilterChip) => (
    <Button
      key={item.key}
      variant={item.active ? 'primary' : 'secondary'}
      aria-pressed={item.active}
      onClick={item.onSelect}
    >
      {item.label}
    </Button>
  );

  return (
    <div className={styles.bar}>
      <div className={styles.row}>
        <div className={styles.search}>
          <TextField
            label={search.label}
            type="search"
            value={search.value}
            maxLength={search.maxLength}
            placeholder={search.placeholder}
            onChange={(event) => search.onChange(event.target.value)}
          />
        </div>
        <div className={styles.chips} role="group" aria-label={primaryLabel}>
          {shown.map(chip)}
        </div>
        {hasMore ? (
          <Button
            variant="ghost"
            aria-expanded={open}
            aria-controls={panelId}
            onClick={() => setOpen((current) => !current)}
          >
            {open ? t('filters.fewer') : t('filters.more')}
            {hiddenOn > 0 ? ` (${formatCount(hiddenOn, locale)})` : ''}
          </Button>
        ) : null}
        {trailing ? <div className={styles.trailing}>{trailing}</div> : null}
      </div>
      {hasMore && open ? (
        <div className={styles.more} id={panelId} role="group" aria-label={secondaryLabel}>
          {hidden.map(chip)}
          {moreExtras}
        </div>
      ) : null}
    </div>
  );
}
