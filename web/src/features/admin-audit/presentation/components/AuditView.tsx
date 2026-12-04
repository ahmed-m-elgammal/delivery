'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import type { AdminAuditState } from '../useAdminAudit';
import { AuditFilters } from './AuditFilters';
import { AuditRow } from './AuditRows';
import styles from './audit.module.css';

/** Read-only trail: every admin action, newest first. */
export function AuditView({ state }: { state: AdminAuditState }) {
  const { t, locale } = useI18n();

  if (state.status === 'loading') {
    return (
      <div className={styles.page}>
        <p className={styles.note}>{t('common.loading')}</p>
      </div>
    );
  }
  if (state.status === 'error') {
    return (
      <div className={styles.page}>
        <EmptyState
          title={t(state.failure === 'notAllowed' ? 'admin.audit.notAllowed' : 'admin.audit.error')}
          hint={t(state.failure === 'notAllowed' ? 'admin.audit.notAllowedHint' : 'admin.audit.errorHint')}
        />
        <Button variant="secondary" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }

  return (
    <div className={styles.page}>
      <p className={styles.note}>{t('admin.audit.subtitle')}</p>
      <AuditFilters state={state} />
      {state.failure ? (
        <p className={styles.error} role="alert">{t(`admin.audit.failure.${state.failure}`)}</p>
      ) : null}

      {state.rows.length === 0 ? (
        state.filtered ? (
          <EmptyState title={t('admin.audit.noMatch')} hint={t('admin.audit.noMatchHint')} />
        ) : (
          <EmptyState title={t('admin.audit.empty')} hint={t('admin.audit.emptyHint')} />
        )
      ) : (
        <>
          <p className={styles.count}>
            {t('admin.audit.count', {
              shown: formatCount(state.rows.length, locale),
              total: formatCount(state.total, locale),
            })}
          </p>
          <ul className={styles.list}>
            {state.rows.map((entry) => (
              <AuditRow key={entry.id} entry={entry} />
            ))}
          </ul>
          {state.hasMore ? (
            <Button variant="secondary" onClick={state.loadMore} disabled={state.loadingMore}>
              {state.loadingMore ? t('common.loading') : t('admin.audit.loadMore')}
            </Button>
          ) : null}
        </>
      )}
    </div>
  );
}
