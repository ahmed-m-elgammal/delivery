'use client';

import { useI18n } from '@/i18n';
import type { LibrarySection } from '../../domain/library';
import styles from './library.module.css';

/**
 * The 41 shelves as chips, with "all" first. A row that scrolls sideways and
 * never wraps, because forty-one chips stacked would push the products off the
 * first screen a phone shows; the row snaps so a thumb can flick along it.
 *
 * A chip is a filter and says so: `aria-pressed` carries the choice for a
 * screen reader, and the chosen one is filled, so the state is visible without
 * reading the list again.
 */
export function LibraryChips({
  sections,
  chosen,
  onChoose,
}: {
  sections: LibrarySection[];
  chosen: string | null;
  onChoose: (id: string | null) => void;
}) {
  const { t, locale } = useI18n();
  const nameOf = (section: LibrarySection) => {
    const first = locale === 'ar' ? section.nameAr : section.nameEn;
    const second = locale === 'ar' ? section.nameEn : section.nameAr;
    return first !== '' ? first : second;
  };

  return (
    <div className={styles.chipRow} role="group" aria-label={t('library.shelves')}>
      <button
        type="button"
        className={`${styles.chip} ${chosen === null ? styles.chipOn : ''}`}
        aria-pressed={chosen === null}
        onClick={() => onChoose(null)}
      >
        {t('library.allShelves')}
      </button>
      {sections.map((section) => (
        <button
          key={section.id}
          type="button"
          className={`${styles.chip} ${chosen === section.id ? styles.chipOn : ''}`}
          aria-pressed={chosen === section.id}
          onClick={() => onChoose(chosen === section.id ? null : section.id)}
        >
          {nameOf(section)}
        </button>
      ))}
    </div>
  );
}
