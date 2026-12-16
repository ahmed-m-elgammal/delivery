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
