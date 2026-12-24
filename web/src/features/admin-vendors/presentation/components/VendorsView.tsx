'use client';

import { useEffect, useRef, useState } from 'react';
import { BarList } from '@/components/charts/BarList';
import { InsightCard } from '@/components/insight/Insight';
import { AppStaleBanner } from '@/components/ui/AppStaleBanner';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { IconPlus, IconStore } from '@/components/ui/icons';
import { Pill, type Tone } from '@/components/ui/Pill';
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
import { TextField } from '@/components/ui/TextField';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import {
  STATUS_FILTERS,
  typeLabel,
  type AdminVendor,
  type VendorStatus,
} from '../../domain/vendors';
import { createPanelStartsOpen } from '../create-panel';
import { busiestVendors, vendorStatusHint } from '../plain-vendors';
import type { AdminVendorsState } from '../useAdminVendors';
import { VendorCreateForm } from './VendorCreateForm';
import { VendorEditForm } from './VendorEditForm';
import { VendorManage } from './VendorManage';
import { VendorPhoneCell } from './VendorPhone';
import { VendorResetPanel } from './VendorResetPanel';
import formStyles from './vendor-form.module.css';
import styles from './vendors.module.css';

const STATUS_TONE: Record<VendorStatus, Tone> = {
  active: 'success',
  draft: 'neutral',
  suspended: 'error',
};

export function VendorsView({ state }: { state: AdminVendorsState }) {
  const { t, locale } = useI18n();
  // The form is a sheet now; only an empty list opens it by itself, and only
  // once the list has actually arrived: a loading state counts zero vendors.
  const [creating, setCreating] = useState(false);
  useEffect(() => {
    if (state.status === 'ready' && createPanelStartsOpen(state.counts.all)) setCreating(true);
  }, [state.status, state.counts.all]);
  const addButton = useRef<HTMLButtonElement>(null);
  // which store is open in the manage sheet, by id: the row object is replaced
  // on every reload, and the sheet must follow the fresh one
  const [manageId, setManageId] = useState<string | null>(null);
  const managing = manageId === null ? null : (state.vendors.find((row) => row.id === manageId) ?? null);
  // The edit sheet is its own sheet, opened from the row or from Manage: it is a
  // single job, and not a mode of the manage sheet.
  const [editId, setEditId] = useState<string | null>(null);
  const editing = editId === null ? null : (state.vendors.find((row) => row.id === editId) ?? null);
  // The reset sheet, for the same reason: a password is set in one job, and the
  // sheet that shows it once should not be a mode of the manage sheet.
  const [resetId, setResetId] = useState<string | null>(null);
  const resetting = resetId === null ? null : (state.vendors.find((row) => row.id === resetId) ?? null);

  /** Closing the sheet puts the cursor back on the button that opened it. */
  const closePanel = () => {
    setCreating(false);
    addButton.current?.focus();
  };

  if (state.status === 'loading') {
    return (
      <div className={layout.page}>
        <Skeleton lines={2} />
        <Skeleton lines={5} title={false} />
      </div>
    );
  }
  if (state.status === 'error') {
    return (
      <div className={layout.page}>
        <EmptyState
          title={t('admin.vendors.error')}
          hint={t('admin.vendors.errorHint')}
          action={
            <Button variant="secondary" onClick={state.reload}>
              {t('common.retry')}
            </Button>
          }
        />
      </div>
    );
  }
  if (state.counts.all === 0) {
    return (
      <div className={layout.page}>
        <EmptyState
          icon={<IconStore size="md" />}
          title={t('admin.vendors.empty')}
          hint={t('admin.vendors.emptyHint')}
          action={
            <Button onClick={() => setCreating(true)}>
              <IconPlus size="sm" />
              {t('admin.vendors.add')}
            </Button>
          }
        />
        {creating ? (
          <Sheet title={t('admin.vendors.add')} onClose={closePanel}>
            <VendorCreateForm state={state} onClose={closePanel} focusFirst />
          </Sheet>
        ) : null}
      </div>
    );
  }

  const count = (value: number) => formatCount(value, locale);
  const nameOf = (vendor: AdminVendor) => (locale === 'ar' ? vendor.nameAr : vendor.nameEn);
  const busy = busiestVendors(state.vendors, nameOf);

  return (
    <div className={layout.page}>
      {state.stale ? <AppStaleBanner /> : null}

      <StatRow columns={3}>
        <StatTile
          label={t('admin.vendors.status.active')}
          value={count(state.counts.active)}
          hint={t('admin.plain.vendors.hint.active')}
        />
        <StatTile
          label={t('admin.vendors.status.draft')}
          value={count(state.counts.draft)}
          hint={t('admin.plain.vendors.hint.draft')}
        />
        <StatTile
          label={t('admin.vendors.status.suspended')}
          value={count(state.counts.suspended)}
          hint={t('admin.plain.vendors.hint.suspended')}
          tone={state.counts.suspended > 0 ? 'alert' : 'default'}
        />
      </StatRow>

      <InsightCard title={t('admin.plain.vendors.busyTitle')}>
        <BarList items={busy} formatValue={count} emptyLabel={t('admin.plain.vendors.busyEmpty')} />
      </InsightCard>

      {state.failure ? (
        <p className={formStyles.error} role="alert">{t(`admin.vendors.failure.${state.failure}`)}</p>
      ) : null}

      <section className={styles.listSection}>
        <div className={layout.toolbar}>
          <div className={layout.toolbarSearch}>
            <TextField
              label={t('admin.vendors.search')}
              placeholder={t('admin.vendors.searchHint')}
              type="search"
              value={state.query}
              onChange={(event) => state.setQuery(event.target.value)}
            />
          </div>
          <div className={layout.toolbarFilters} role="group" aria-label={t('admin.vendors.filterLabel')}>
            {STATUS_FILTERS.map((status) => (
              <Button
                key={status}
                variant="quiet"
                aria-pressed={state.statusFilter === status}
                onClick={() => state.setStatusFilter(status)}
              >
                <span className={styles.filterLabel}>
                  <span>{t(`admin.vendors.status.${status}`)}</span>
                  <span className={styles.count}>{count(state.counts[status])}</span>
                </span>
              </Button>
            ))}
          </div>
          <div className={layout.toolbarEnd}>
            <Button
              ref={addButton}
              variant="primary"
              onClick={() => setCreating(true)}
              aria-expanded={creating}
            >
              <IconPlus size="sm" />
              {t('admin.vendors.add')}
            </Button>
          </div>
        </div>

        {state.visible.length === 0 ? (
          <EmptyState
            icon={<IconStore size="md" />}
            title={t('admin.vendors.noMatch')}
            hint={t('admin.vendors.noMatchHint')}
            action={
              <Button
                variant="secondary"
                onClick={() => {
                  state.setQuery('');
                  state.setStatusFilter('all');
                }}
              >
                {t('admin.vendors.noMatchClear')}
              </Button>
            }
          />
        ) : (
          <Table plain label={t('admin.vendors.title')}>
            <TableHead>
              <TableRow>
                <TableHeaderCell>{t('admin.vendors.tableVendor')}</TableHeaderCell>
                <TableHeaderCell className={styles.phoneColumn}>
                  {t('admin.vendors.phone')}
                </TableHeaderCell>
                <TableHeaderCell>{t('admin.vendors.tableStatus')}</TableHeaderCell>
                <TableHeaderCell>{t('admin.vendors.tableDelivery')}</TableHeaderCell>
                <TableHeaderCell numeric>{t('admin.vendors.branches')}</TableHeaderCell>
                <TableHeaderCell numeric>{t('admin.vendors.ordersToday')}</TableHeaderCell>
                <TableHeaderCell>{''}</TableHeaderCell>
              </TableRow>
            </TableHead>
            <TableBody>
              {state.visible.map((vendor) => (
                <TableRow key={vendor.id}>
                  <TableCell wrap>
                    <div className={styles.identity}>
                      <span className={styles.name}>{nameOf(vendor)}</span>
                      <span className={styles.meta}>
                        {state.types.length > 0
                          ? typeLabel(state.types, vendor.typeCode, locale)
                          : t(`admin.vendors.type.${vendor.typeCode}`)}
                      </span>
                      <span className={styles.rowHint}>{t(vendorStatusHint(vendor))}</span>
                      {/* On a phone the table is wider than the screen, and a number
                          the operator has to scroll sideways to read is one they
                          will not call from. Below the breakpoint it sits here,
                          in the row's own cell, and the column goes away. */}
                      <span className={styles.phoneNarrow}>
                        <VendorPhoneCell vendor={vendor} />
                      </span>
                    </div>
                  </TableCell>
                  <TableCell className={styles.phoneColumn}>
                    <VendorPhoneCell vendor={vendor} />
                  </TableCell>
                  <TableCell>
                    <div className={styles.pills}>
                      <Pill tone={STATUS_TONE[vendor.status]} dot>
                        {t(`admin.vendors.status.${vendor.status}`)}
                      </Pill>
                      {vendor.isBusy ? <Pill tone="warning" dot>{t('admin.vendors.busy')}</Pill> : null}
                      {vendor.autoConfirm ? (
                        <Pill tone="primary" dot>{t('admin.vendors.autoConfirm')}</Pill>
                      ) : null}
                    </div>
                  </TableCell>
                  <TableCell muted>{t(`admin.vendors.mode.${vendor.deliveryMode}`)}</TableCell>
                  <TableCell numeric>{formatCount(vendor.branchCount, locale)}</TableCell>
                  <TableCell numeric>
                    {formatCount(vendor.ordersToday, locale)}
                    {vendor.ordersTodayCancelled > 0 ? (
                      <span className={styles.meta}>
                        {' · '}
                        {formatCount(vendor.ordersTodayCancelled, locale)}{' '}
                        {t('admin.vendors.ordersTodayCancelled')}
                      </span>
                    ) : null}
                  </TableCell>
                  <TableCell>
                    <div className={styles.actions}>
                      <Button variant="ghost" onClick={() => setEditId(vendor.id)}>
                        {t('admin.vendors.edit.action')}
                      </Button>
                      <Button variant="ghost" onClick={() => setManageId(vendor.id)}>
                        {t('admin.vendors.manage')}
                      </Button>
                    </div>
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        )}
      </section>

      {creating ? (
        <Sheet title={t('admin.vendors.add')} onClose={closePanel}>
          <VendorCreateForm state={state} onClose={closePanel} focusFirst />
        </Sheet>
      ) : null}

      {managing ? (
        <VendorManage
          vendor={managing}
          state={state}
          onClose={() => setManageId(null)}
          onEdit={() => {
            setEditId(managing.id);
            setManageId(null);
          }}
          onReset={() => {
            setResetId(managing.id);
            setManageId(null);
          }}
        />
      ) : null}

      {editing ? (
        <Sheet title={t('admin.vendors.edit.title')} onClose={() => setEditId(null)}>
          <VendorEditForm vendor={editing} state={state} onClose={() => setEditId(null)} />
        </Sheet>
      ) : null}

      {resetting ? (
        <Sheet
          title={locale === 'ar' ? resetting.nameAr : resetting.nameEn}
          onClose={() => setResetId(null)}
        >
          <VendorResetPanel
            vendor={resetting}
            state={state}
            onClose={() => setResetId(null)}
          />
        </Sheet>
      ) : null}

    </div>
  );
}
