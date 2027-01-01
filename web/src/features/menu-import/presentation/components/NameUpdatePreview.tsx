'use client';

// What update mode would do, before anything is sent: how many items get an
// Arabic name, how many would replace one that exists, and every row that is
// refused with its line and reason. A refused row is never silent here, which is
// the whole difference between this mode and the create import's skip counter.
import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { EmptyState } from '@/components/ui/EmptyState';
import { Pill } from '@/components/ui/Pill';
import { formatCount, formatPlural } from '@/lib/format';
import type { Locale } from '@/i18n';
import { useI18n } from '@/i18n';
import { REFUSED, type NameUpdateRowPlan } from '../../domain/nameUpdates';
import type { MenuImportState } from '../useMenuImport';
import styles from './import.module.css';

const ROWS_SHOWN = 10;

function plural(t: ReturnType<typeof useI18n>['t'], locale: Locale, base: string, value: number) {
  return formatPlural(value, locale, t, {
    one: `${base}.one`,
    two: `${base}.two`,
    few: `${base}.few`,
    many: `${base}.many`,
  });
}

function RefusedRow({ row }: { row: NameUpdateRowPlan }) {
  const { t, locale } = useI18n();
  return (
    <div className={`${styles.row} ${styles.rowError}`}>
      <span className={styles.line}>{formatCount(row.line, locale)}</span>
      <div className={styles.rowText}>
        <span className={styles.cells}>
          {row.cells.map((cell, index) =>
            cell === '' ? null : (
              <bdi key={index} className={styles.cell}>
                {cell}
              </bdi>
            ),
          )}
        </span>
        <div className={styles.rowPills}>
          <Pill tone="error">{t(`import.names.status.${row.status}`)}</Pill>
        </div>
      </div>
    </div>
  );
}

function UpdateRow({ row }: { row: NameUpdateRowPlan }) {
  const { t, locale } = useI18n();
  return (
    <div className={styles.row}>
      <span className={styles.line}>{formatCount(row.line, locale)}</span>
      <div className={styles.rowText}>
        {/* the English name the item was found by, then the Arabic name it gets.
            The row's own direction is fixed to left-to-right: left to inherit the
            paragraph's, an RTL page mirrors the arrow and reorders the pair, so
            "English → Arabic" drew as "Arabic ← English". Each name keeps its
            own isolation, so the Arabic still reads right to left inside itself,
            and the line reads the same way round in both languages. */}
        <span
          className={styles.rowName}
          dir="ltr"
          aria-label={t('import.names.updateLine', { en: row.nameEn, ar: row.nameAr })}
        >
          <bdi>{row.nameEn}</bdi> <span aria-hidden="true">→</span> <bdi>{row.nameAr}</bdi>
        </span>
        {row.status === 'replace' && row.currentNameAr !== '' ? (
          <span className={styles.rowMeta}>
            {t('import.names.was', { name: row.currentNameAr })}
          </span>
        ) : null}
      </div>
    </div>
  );
}

export function NameUpdatePreview({ state }: { state: MenuImportState }) {
  const { t, locale } = useI18n();
  const [showAll, setShowAll] = useState(false);
  const sheet = state.nameSheet;
  if (!sheet || !sheet.headerOk) {
    return <EmptyState title={t('import.names.headerTitle')} hint={t('import.names.headerHint')} />;
  }
  const plan = state.namePlan;
  const refused = plan ? plan.rows.filter((row) => REFUSED.includes(row.status)) : [];
  const updates = plan ? plan.rows.filter((row) => row.status === 'update' || row.status === 'replace') : [];
  const writing = updates.length;
  const replacing = plan?.counts.replace ?? 0;
  const leftAlone = plan?.counts.hasArabic ?? 0;
  return (
    <>
      <div className={styles.summary}>
        {plan ? <Pill tone="success">{plural(t, locale, 'import.names.ready', writing)}</Pill> : null}
        {replacing > 0 ? <Pill tone="warning">{plural(t, locale, 'import.names.replacing', replacing)}</Pill> : null}
        {leftAlone > 0 ? <Pill tone="neutral">{plural(t, locale, 'import.names.leftAlone', leftAlone)}</Pill> : null}
        {refused.length > 0 ? <Pill tone="error">{plural(t, locale, 'import.names.refused', refused.length)}</Pill> : null}
      </div>
      <p className={styles.hint}>
        {state.checking ? t('import.names.checking') : plan ? t('import.names.nothingWritten') : t('import.names.waiting')}
      </p>
      <label className={styles.replace}>
        <input
          type="checkbox"
          checked={state.replaceExisting}
          onChange={(event) => state.setReplaceExisting(event.target.checked)}
        />
        {t('import.names.replace')}
        <small>{t('import.names.replaceHint')}</small>
      </label>
      {replacing > 0 ? <Callout tone="warning">{t('import.names.replaceWarning')}</Callout> : null}
      {refused.length > 0 ? (
        <section className={styles.list} aria-label={t('import.names.refusedTitle')}>
          {(showAll ? refused : refused.slice(0, ROWS_SHOWN)).map((row) => (
            <RefusedRow key={row.line} row={row} />
          ))}
          {/* every refused row is named by its line, so a count is not enough:
              a sheet can refuse thousands, and the vendor has to be able to read
              them all and fix them */}
          {refused.length > ROWS_SHOWN ? (
            <div className={styles.actions}>
              <Button variant="quiet" onClick={() => setShowAll(!showAll)}>
                {showAll
                  ? t('import.names.showFewer')
                  : plural(t, locale, 'import.names.showAll', refused.length)}
              </Button>
            </div>
          ) : null}
        </section>
      ) : null}
      {updates.length > 0 ? (
        <section className={styles.list} aria-label={t('import.names.updatesTitle')}>
          {updates.slice(0, ROWS_SHOWN).map((row) => (
            <UpdateRow key={row.line} row={row} />
          ))}
          {updates.length > ROWS_SHOWN ? (
            <p className={styles.hint}>{plural(t, locale, 'import.names.andMore', updates.length - ROWS_SHOWN)}</p>
          ) : null}
        </section>
      ) : null}
    </>
  );
}