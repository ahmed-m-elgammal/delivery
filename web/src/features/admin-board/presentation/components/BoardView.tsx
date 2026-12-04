'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { Pill } from '@/components/ui/Pill';
import { useNow } from '@/features/orders/presentation/useNow';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import { OrderCard } from '../../../admin-orders/presentation/components/OrderCard';
import type { AdminBoardState } from '../useAdminBoard';
import styles from './board.module.css';

/** The elapsed minute count only needs a tick every few seconds. */
const CLOCK_TICK_MS = 15_000;

export function BoardView({ state }: { state: AdminBoardState }) {
  const { t, locale } = useI18n();
  const now = useNow(CLOCK_TICK_MS);

  if (state.status === 'error') {
    return (
      <div className={styles.page}>
        <EmptyState title={t('admin.board.error')} hint={t('admin.board.errorHint')} />
        <Button variant="secondary" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }
  if (state.status === 'loading') {
    return (
      <div className={styles.page}>
        <p className={styles.note}>{t('common.loading')}</p>
      </div>
    );
  }

  const { columns, unplaced } = state.layout;
  const connectionKey = `admin.board.connection.${state.connection}`;

  return (
    <div className={styles.page}>
      <div className={styles.topline}>
        <p className={styles.note}>{t('admin.board.subtitle')}</p>
        <Pill tone={state.connection === 'live' ? 'success' : 'warning'}>{t(connectionKey)}</Pill>
      </div>

      {state.openCount === 0 ? (
        <EmptyState title={t('admin.board.empty')} hint={t('admin.board.emptyHint')} />
      ) : (
        <div className={styles.board}>
          {columns.map(({ step, rows }) => (
            <section key={step.code} className={styles.column}>
              <header className={styles.columnHeader}>
                <h2 className={styles.columnTitle}>{t(step.labelKey)}</h2>
                <span className={styles.columnCount}>{formatCount(rows.length, locale)}</span>
              </header>
              {rows.length === 0 ? (
                <p className={styles.columnEmpty}>{t('admin.board.columnEmpty')}</p>
              ) : (
                <ul className={styles.cards}>
                  {rows.map((row) => (
                    <li key={row.id}>
                      <OrderCard row={row} steps={state.steps} now={now} actions={state.actions} compact />
                    </li>
                  ))}
                </ul>
              )}
            </section>
          ))}
          {unplaced.length > 0 ? (
            <section className={styles.column}>
              <header className={styles.columnHeader}>
                <h2 className={styles.columnTitle}>{t('admin.board.otherStatus')}</h2>
                <span className={styles.columnCount}>{formatCount(unplaced.length, locale)}</span>
              </header>
              <ul className={styles.cards}>
                {unplaced.map((row) => (
                  <li key={row.id}>
                      <OrderCard row={row} steps={state.steps} now={now} actions={state.actions} compact />
                    </li>
                ))}
              </ul>
            </section>
          ) : null}
        </div>
      )}
    </div>
  );
}
