'use client';

// The small set of pieces every plain-language admin card is built from: a
// card, one lead sentence with what it means, a headline figure, and a table
// folded under Details so the screen opens on the story, not the rows.
import type { ReactNode } from 'react';
import { useI18n } from '@/i18n';
import styles from './insight.module.css';

export function InsightCard({
  title,
  meta,
  actions,
  children,
}: {
  title: string;
  meta?: string;
  /** The one control this card owns, on the same line as its title. */
  actions?: ReactNode;
  children: ReactNode;
}) {
  return (
    <section className={styles.card}>
      <header className={styles.head}>
        <div className={styles.headText}>
          <h2 className={styles.title}>{title}</h2>
          {meta ? <span className={styles.meta}>{meta}</span> : null}
        </div>
        {actions ? <div className={styles.headActions}>{actions}</div> : null}
      </header>
      {children}
    </section>
  );
}

/** One plain sentence, an optional named best and worst, and what it means. */
export function InsightLead({
  lead,
  names,
  means,
}: {
  lead: string;
  names?: string | null;
  /** The definition of the figures, for a card whose lead still needs one. */
  means?: string;
}) {
  const { t } = useI18n();
  return (
    <div className={styles.leadBlock}>
      <p className={styles.lead}>{lead}</p>
      {names ? <p className={styles.leadNames}>{names}</p> : null}
      {means ? (
        <p className={styles.leadMeans}>{`${t('admin.plain.whatMeans')}: ${means}`}</p>
      ) : null}
    </div>
  );
}

export function InsightTiles({ children }: { children: ReactNode }) {
  return <div className={styles.tiles}>{children}</div>;
}

export function InsightTile({
  label,
  value,
  hint,
  delta,
  tone,
}: {
  label: string;
  value: ReactNode;
  hint?: ReactNode;
  delta?: ReactNode;
  /** How much the figure asks for the eye: money leads, a problem is tinted
   *  alert, and a plain count stays quiet. Colour appears when there is
   *  something to say, so a zero stays quiet. */
  tone?: 'lead' | 'alert' | 'quiet';
}) {
  const toneClass =
    tone === 'lead'
      ? styles.tileLead
      : tone === 'alert'
        ? styles.tileAlert
        : tone === 'quiet'
          ? styles.tileQuiet
          : '';
  return (
    <div className={toneClass ? `${styles.tile} ${toneClass}` : styles.tile}>
      <span className={styles.tileLabel}>{label}</span>
      <span className={styles.tileValue}>{value}</span>
      {delta ? <span className={styles.tileDelta}>{delta}</span> : null}
      {hint ? <span className={styles.tileHint}>{hint}</span> : null}
    </div>
  );
}

export function InsightCharts({ children }: { children: ReactNode }) {
  return <div className={styles.chartGrid}>{children}</div>;
}

/** Folded by default. The table inside scrolls sideways on a phone. */
export function InsightDetails({ children }: { children: ReactNode }) {
  const { t } = useI18n();
  return (
    <details className={styles.details}>
      <summary className={styles.detailsSummary}>{t('admin.charts.details')}</summary>
      {children}
    </details>
  );
}

export function InsightTable({ children }: { children: ReactNode }) {
  return (
    <div className={styles.tableWrap}>
      <table className={styles.table}>{children}</table>
    </div>
  );
}
