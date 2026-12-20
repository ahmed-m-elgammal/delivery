'use client';

// Where a branch is on the map, set from the dashboard.
//
// The picker is the one the dashboard already has (features/map, the same
// MapLibre canvas as map-preview): a tap, a drag or the admin's own position,
// and the pin it shows is the point that gets saved. Nothing here draws a
// second map.
//
// One branch at a time is open, because the picker is a map and two maps in one
// sheet is a scrolling contest. Saving reloads the rows from the database, so
// the pin the screen shows afterwards is the one stored, not the one typed.
//
// The point comes from the picker's `draft`, which is the point the map or the
// two number fields make right now. Save stays shut while the fields do not
// make one, so an empty or half-typed pair can never be stored as a zero.
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { Skeleton } from '@/components/ui/Skeleton';
import { useI18n } from '@/i18n';
import { formatDecimal } from '@/lib/format';
import type { GeoPoint } from '@/features/map/domain/geo';
import { PinPicker } from '@/features/map/presentation/components/PinPicker';
import { usePinPicker } from '@/features/map/presentation/usePinPicker';
import type { AdminBranch } from '../../domain/branch-location';
import type { AdminBranchLocationState } from '../useAdminBranchLocation';
import styles from './vendors.module.css';

export function BranchLocationPanel({ state }: { state: AdminBranchLocationState }) {
  const { t, locale } = useI18n();

  return (
    <section className={styles.branchSection} aria-label={t('admin.vendors.branchLocation')}>
      <div className={styles.branchHead}>
        <h3 className={styles.branchTitle}>{t('admin.vendors.branchLocation')}</h3>
        <p className={styles.meta}>{t('admin.vendors.branchLocationHint')}</p>
      </div>

      {state.status === 'loading' ? <Skeleton lines={2} title={false} /> : null}

      {state.status === 'error' ? (
        <p className={styles.meta} role="alert">
          {t(`admin.vendors.branchFailure.${state.failure ?? 'failed'}`)}
        </p>
      ) : null}

      {state.status === 'ready' && state.branches.length === 0 ? (
        <p className={styles.meta}>{t('admin.vendors.branchNoBranches')}</p>
      ) : null}

      {state.status === 'ready' ? (
        <ul className={styles.branchList}>
          {state.branches.map((branch) => (
            <li key={branch.id} className={styles.branchRow}>
              <div className={styles.branchIdentity}>
                <span className={styles.name}>{branch.name || t('admin.vendors.branchUnnamed')}</span>
                {branch.address ? <span className={styles.meta}>{branch.address}</span> : null}
                <span className={styles.meta}>
                  {branch.point ? (
                    <>
                      {t('admin.vendors.branchPointLabel')}{' '}
                      {/* the pair is isolated and left to right, so the two
                          numbers never swap places in an Arabic line */}
                      <span dir="ltr">
                        {t('admin.vendors.branchPoint', {
                          lat: formatDecimal(branch.point.lat, locale),
                          lon: formatDecimal(branch.point.lon, locale),
                        })}
                      </span>
                    </>
                  ) : (
                    t('admin.vendors.branchNoPoint')
                  )}
                </span>
              </div>
              {state.editing !== branch.id ? (
                <Button variant="ghost" onClick={() => state.edit(branch.id)}>
                  {t('admin.vendors.branchSetLocation')}
                </Button>
              ) : null}
              {state.editing === branch.id ? (
                <BranchPinEditor
                  branch={branch}
                  saving={state.saving}
                  onSave={(point) => void state.save(branch.id, point)}
                  onCancel={() => state.edit(null)}
                />
              ) : null}
            </li>
          ))}
        </ul>
      ) : null}

      {state.status === 'ready' && state.failure && state.editing === null ? (
        <Callout tone="danger">{t(`admin.vendors.branchFailure.${state.failure}`)}</Callout>
      ) : null}
    </section>
  );
}

/** The picker for one branch, with the three things that end it: save, cancel, clear. */
function BranchPinEditor({
  branch,
  saving,
  onSave,
  onCancel,
}: {
  branch: AdminBranch;
  saving: boolean;
  onSave: (point: GeoPoint | null) => void;
  onCancel: () => void;
}) {
  const { t } = useI18n();
  const picker = usePinPicker(branch.point);

  return (
    <div className={styles.branchEditor}>
      <PinPicker state={picker} />
      <div className={styles.branchEditorActions}>
        <Button variant="secondary" onClick={onCancel} disabled={saving}>
          {t('admin.vendors.branchCancel')}
        </Button>
        {branch.point ? (
          <Button variant="ghost" disabled={saving} onClick={() => onSave(null)}>
            {t('admin.vendors.branchClearLocation')}
          </Button>
        ) : null}
        <Button
          variant="primary"
          disabled={saving || picker.draft === null}
          onClick={() => picker.draft && onSave(picker.draft)}
        >
          {saving ? t('admin.vendors.branchSaving') : t('admin.vendors.branchSaveLocation')}
        </Button>
      </div>
    </div>
  );
}
