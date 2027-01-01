'use client';

// The approvals queue on the shared layer: the numbers first, then one table of
// what is waiting, and the proposal itself in a side sheet where the decision is
// made. A row never carries a filled button: the sheet's approve is the one
// primary action on the screen.
import { useMemo, useState } from 'react';
import { Callout } from '@/components/ui/Callout';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { LinkButton } from '@/components/ui/LinkButton';
import { Sheet } from '@/components/ui/Sheet';
import { Skeleton } from '@/components/ui/Skeleton';
import { StatRow, StatTile } from '@/components/ui/StatTile';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeaderCell,
  TableRow,
} from '@/components/ui/Table';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import { formatCount, formatDay } from '@/lib/format';
import { cairoDayIso } from '@/features/hours/domain/hours';
import { matchesApprovalQuery, pick, type PendingEdit } from '../../domain/approvals';
import { useBulkSelection } from '../useBulkSelection';
import {
  changeKeys,
  countKinds,
  filterApprovals,
  type ApprovalFilter,
} from '../approval-rows';
import type { MenuApprovalsState } from '../useMenuApprovals';
import { ApprovalDetail } from './ApprovalDetail';
import { ApprovalsToolbar } from './ApprovalsToolbar';
import { BulkApproveBar } from './BulkApproveBar';
import styles from './approvals.module.css';

/**
 * How many rows the table draws. The queue holds every shop's pending rows and
 * one pharmacy load adds thousands, so the page is capped and says what it is
 * showing; the counts above the table are always the real totals.
 */
const ROWS_SHOWN = 100;

export function ApprovalsView({ state }: { state: MenuApprovalsState }) {
  const { t, locale } = useI18n();
  const [query, setQuery] = useState('');
  const [filter, setFilter] = useState<ApprovalFilter>('all');
  const [openId, setOpenId] = useState<string | null>(null);
  // one shop at a time: the queue is oldest-first and capped, so a store's rows
  // are unreachable without narrowing it, and the store that matters most (a new
  // pharmacy with thousands of rows) sorts to the bottom of the pile
  const [store, setStore] = useState<string | null>(null);


  const counts = useMemo(() => countKinds(state.edits), [state.edits]);
  const stores = useMemo(() => {
    const byId = new Map<string, { name: string; count: number }>();
    for (const edit of state.edits) {
      if (edit.vendorId === '') continue;
      const entry = byId.get(edit.vendorId) ?? { name: pick(edit.vendorName, locale), count: 0 };
      entry.count += 1;
      byId.set(edit.vendorId, entry);
    }
    return [...byId.entries()]
      .map(([id, entry]) => ({ id, ...entry }))
      .sort((left, right) => left.name.localeCompare(right.name));
  }, [state.edits, locale]);
  const inStore = store === null ? state.edits : state.edits.filter((edit) => edit.vendorId === store);
  const searched = inStore.filter((edit) => matchesApprovalQuery(edit, query));
  const shown = filterApprovals(searched, filter);
  const searching = query.trim() !== '';
  const filtering = filter !== 'all';
  const open = openId === null ? null : (state.edits.find((edit) => edit.id === openId) ?? null);
  const selection = useBulkSelection(state.edits, shown, store);
  const nameOf = (edit: PendingEdit) => pick(edit.name, locale);
  const count = (value: number) => formatCount(value, locale);
  // the queue is unbounded by design (every shop's pending rows in one list), so
  // the table draws a page of it. The counts above are the real totals.
  const page = shown.slice(0, ROWS_SHOWN);

  if (state.loading) {
    return (
      <div className={layout.page}>
        <Skeleton lines={1} />
        <Skeleton lines={6} title={false} />
      </div>
    );
  }

  if (state.edits.length === 0) {
    return (
      <div className={layout.page}>
        {!state.bulkOutcome ? null : (
          <Callout tone={state.bulkOutcome.failed.length === 0 ? 'success' : 'danger'}>
            {state.bulkOutcome.failed.length === 0
              ? t('approvals.bulk.done', { approved: count(state.bulkOutcome.approved.length) })
              : t('approvals.bulk.partial', {
                  approved: count(state.bulkOutcome.approved.length),
                  failed: count(state.bulkOutcome.failed.length),
                })}
          </Callout>
        )}
        <EmptyState
          title={t('approvals.empty.title')}
          hint={t('approvals.empty.hint')}
          action={<LinkButton href="/admin/vendors/">{t('approvals.emptyAction')}</LinkButton>}
        />
      </div>
    );
  }

  return (
    <div className={layout.page}>
      {state.error ? (
        <Callout tone="danger">{t(`approvals.error.${state.error}`)}</Callout>
      ) : null}

      <StatRow columns={4}>
        <StatTile
          label={t('approvals.stat.waiting')}
          value={count(counts.all)}
          hint={t('approvals.stat.waitingHint')}
          tone="lead"
        />
        <StatTile label={t('approvals.stat.new')} value={count(counts.new)} hint={t('approvals.stat.newHint')} />
        <StatTile
          label={t('approvals.stat.change')}
          value={count(counts.change)}
          hint={t('approvals.stat.changeHint')}
        />
        <StatTile
          label={t('approvals.stat.broken')}
          value={count(counts.broken)}
          hint={t('approvals.stat.brokenHint')}
          tone={counts.broken > 0 ? 'alert' : 'default'}
        />
      </StatRow>

      <ApprovalsToolbar
        query={query}
        onQuery={setQuery}
        filter={filter}
        onFilter={setFilter}
        store={store}
        onStore={(next) => {
          // a tick that refers to a row you can no longer see must not survive:
          // the row it names is not on this screen any more
          setStore(next);
          selection.clear();
        }}
        stores={stores}
        counts={counts}
        narrowed={searching || filtering || store !== null}
        onClear={() => {
          setQuery('');
          setFilter('all');
          setStore(null);
        }}
      />

      {shown.length > 0 || Boolean(state.bulkOutcome) ? (
        <BulkApproveBar
          selected={selection.selected.size}
          vendorTotal={selection.vendorTotal}
          skipped={selection.plan.skipped.length}
          refused={selection.plan.refused !== null}
          hidden={selection.hidden}
          canSelectAll={selection.canSelectAll}
          running={state.bulkRunning}
          progress={state.bulkProgress}
          outcome={state.bulkOutcome}
          onSelectAll={selection.selectAllShown}
          onClear={() => {
            selection.clear();
            state.clearBulkOutcome();
          }}
          onApprove={() => void state.approveMany(selection.plan)}
          onCancel={() => state.cancelBulk()}
        />
      ) : null}

      {shown.length === 0 ? (
        <EmptyState
          title={t('approvals.noMatch.title')}
          hint={t('approvals.noMatch.hint')}
          action={
            <Button
              variant="secondary"
              onClick={() => {
                setQuery('');
                setFilter('all');
                setStore(null);
              }}
            >
              {t('approvals.noMatch.clear')}
            </Button>
          }
        />
      ) : (
        <Table label={t('approvals.title')}>
          <TableHead>
            <TableRow>
              <TableHeaderCell>{''}</TableHeaderCell>
              <TableHeaderCell>{t('approvals.tableItem')}</TableHeaderCell>
              <TableHeaderCell>{t('approvals.tableVendor')}</TableHeaderCell>
              <TableHeaderCell>{t('approvals.tableWhat')}</TableHeaderCell>
              <TableHeaderCell>{t('approvals.tableSent')}</TableHeaderCell>
              <TableHeaderCell>{''}</TableHeaderCell>
            </TableRow>
          </TableHead>
          <TableBody>
            {page.map((edit) => (
              <TableRow key={edit.id}>
                <TableCell>
                  <input
                    type="checkbox"
                    className={styles.tick}
                    aria-label={t('approvals.bulk.tick', { item: nameOf(edit) || t('approvals.noName') })}
                    checked={selection.selected.has(edit.id)}
                    disabled={
                      state.bulkRunning ||
                      (selection.vendor !== null && selection.vendor !== edit.vendorId)
                    }
                    onChange={() => selection.toggle(edit.id)}
                  />
                </TableCell>
                <TableCell wrap>
                  <span className={styles.identity}>
                    <span className={styles.name}>
                      <bdi>{nameOf(edit) || t('approvals.noName')}</bdi>
                    </span>
                    {pick(edit.category, locale) === '' ? null : (
                      <span className={styles.meta}>
                        <bdi>{pick(edit.category, locale)}</bdi>
                      </span>
                    )}
                  </span>
                </TableCell>
                <TableCell muted wrap>
                  <bdi>{pick(edit.vendorName, locale)}</bdi>
                </TableCell>
                <TableCell wrap>
                  <span className={styles.what}>
                    {changeKeys(edit).map((key) => (
                      <span key={key} className={edit.optionsProblem ? styles.whatBroken : undefined}>
                        {t(key)}
                      </span>
                    ))}
                  </span>
                </TableCell>
                <TableCell muted>
                  {formatDay(cairoDayIso(new Date(edit.submittedAt).getTime()), locale)}
                </TableCell>
                <TableCell>
                  <Button variant="ghost" onClick={() => setOpenId(edit.id)}>
                    {t('approvals.review')}
                  </Button>
                </TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
      )}

      {shown.length > ROWS_SHOWN ? (
        <p className={styles.capped}>{t('approvals.matching', { shown: count(page.length), total: count(shown.length) })}</p>
      ) : null}

      {open ? (
        <Sheet
          title={nameOf(open) || t('approvals.noName')}
          description={t('approvals.sheet.sent', {
            store: pick(open.vendorName, locale),
            day: formatDay(cairoDayIso(new Date(open.submittedAt).getTime()), locale),
          })}
          onClose={() => setOpenId(null)}
          footer={
            <div className={styles.sheetActions}>
              <Button
                variant="secondary"
                disabled={state.busyId !== null || state.bulkRunning}
                onClick={() => void state.reject(open)}
              >
                {t('approvals.reject')}
              </Button>
              <Button
                disabled={state.busyId !== null || state.bulkRunning || Boolean(open.optionsProblem)}
                onClick={() => void state.approve(open)}
              >
                {state.busyId === open.id ? t('approvals.working') : t('approvals.approve')}
              </Button>
            </div>
          }
        >
          <ApprovalDetail edit={open} />
        </Sheet>
      ) : null}
    </div>
  );
}
