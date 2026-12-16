'use client';

// Read-only trail: every admin action, newest first. One filter row, one table,
// and a count that says how much of the log is on screen. Nothing here writes.
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { EmptyState } from '@/components/ui/EmptyState';
import { Skeleton } from '@/components/ui/Skeleton';
import {
  Table,
  TableBody,
  TableHead,
  TableHeaderCell,
  TableRow,
} from '@/components/ui/Table';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import type { AdminAuditState } from '../useAdminAudit';
import { AuditFilters } from './AuditFilters';
import { AuditRow } from './AuditRows';
import styles from './audit.module.css';

export function AuditView({ state }: { state: AdminAuditState }) {
  const { t, locale } = useI18n();

  if (state.status === 'loading') {
    return (
      <div className={layout.page}>
        <Skeleton lines={2} />
        <Skeleton lines={6} title={false} />
      </div>
    );
  }
  if (state.status === 'error') {
    // a session that is not an admin's cannot be fixed by trying again
    return (
      <div className={layout.page}>
        {state.failure === 'notAllowed' ? (
          <EmptyState title={t('admin.audit.notAllowed')} hint={t('admin.audit.notAllowedHint')} />
        ) : (
          <EmptyState
            title={t('admin.audit.error')}
            hint={t('admin.audit.errorHint')}
            action={
              <Button variant="secondary" onClick={state.reload}>
                {t('common.retry')}
              </Button>
            }
          />
        )}
      </div>
    );
  }

  return (
    <div className={layout.page}>
      <section className={layout.section}>
        <AuditFilters state={state} />

        {state.failure ? (
          <Callout tone="danger">{t(`admin.audit.failure.${state.failure}`)}</Callout>
        ) : null}

        <div className={layout.sectionHead}>
          <span className={layout.sectionMeta}>
            {t('admin.audit.count', {
              shown: formatCount(state.rows.length, locale),
              total: formatCount(state.total, locale),
            })}
          </span>
          <span className={layout.sectionMeta}>{t('admin.audit.readOnly')}</span>
        </div>

        {state.rows.length === 0 ? (
          state.filtered ? (
            <EmptyState title={t('admin.audit.noMatch')} hint={t('admin.audit.noMatchHint')} />
          ) : (
            <EmptyState title={t('admin.audit.empty')} hint={t('admin.audit.emptyHint')} />
          )
        ) : (
          <Table plain label={t('admin.audit.title')}>
            <TableHead>
              <TableRow>
                <TableHeaderCell>{t('admin.audit.tableWhen')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.audit.actor')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.audit.action')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.audit.tableTarget')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.audit.tableDetails')}</TableHeaderCell>
              </TableRow>
            </TableHead>
            <TableBody>
              {state.rows.map((entry) => (
                <AuditRow key={entry.id} entry={entry} />
              ))}
            </TableBody>
          </Table>
        )}

        {state.hasMore ? (
          <div className={styles.more}>
            <Button variant="secondary" onClick={state.loadMore} disabled={state.loadingMore}>
              {state.loadingMore ? t('common.loading') : t('admin.audit.loadMore')}
            </Button>
          </div>
        ) : null}
      </section>
    </div>
  );
}
