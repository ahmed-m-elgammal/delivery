'use client';

// Who did it, what they did, and when: the three filters the trail needs. The
// action filter is grouped by the work it belongs to, so an admin picks "a rider"
// instead of hunting fourteen codes, and the days are typed day first in both
// languages rather than read from a browser field that prints mm/dd/yyyy.
import { Button } from '@/components/ui/Button';
import { DateField } from '@/components/ui/DateField';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { AUDIT_FAMILIES, AUDIT_ACTIONS } from '../../domain/audit';
import type { AdminAuditState } from '../useAdminAudit';
import styles from './audit.module.css';

const KNOWN: ReadonlyArray<string> = [...AUDIT_ACTIONS];
const OTHER = 'other';

/** The codes a family does not claim, so an action added later is still reachable. */
const UNFILED = KNOWN.filter(
  (code) => !AUDIT_FAMILIES.some((group) => group.actions.includes(code)),
);

export function AuditFilters({ state }: { state: AdminAuditState }) {
  const { t } = useI18n();
  const showMatches = state.actor === null && state.actorMatches.length > 0;

  return (
    <div className={styles.filters}>
      <div className={styles.actorBox}>
        <TextField
          label={t('admin.audit.actor')}
          placeholder={t('admin.audit.actorHint')}
          type="search"
          value={state.actorQuery}
          onChange={(event) => state.setActorQuery(event.target.value)}
        />
        {showMatches ? (
          <ul className={styles.matches} aria-label={t('admin.audit.actorMatches')}>
            {state.actorMatches.map((match) => (
              <li key={match.id}>
                <button type="button" className={styles.match} onClick={() => state.chooseActor(match)}>
                  <span>{match.name}</span>
                  {match.phone ? <span className={styles.matchPhone}>{match.phone}</span> : null}
                </button>
              </li>
            ))}
          </ul>
        ) : null}
        {state.actor ? (
          <span className={styles.chosen}>
            <span className={styles.chosenName}>{state.actor.name}</span>
            <Button variant="ghost" onClick={state.clearActor}>
              {t('admin.audit.actorClear')}
            </Button>
          </span>
        ) : null}
      </div>

      {/* The order number: the trail can be asked who did something to one order,
          which is the question an operator actually brings to it (MK-001065). */}
      <div className={styles.orderBox}>
        <TextField
          label={t('admin.audit.order')}
          placeholder={t('admin.audit.orderHint')}
          type="search"
          dir="ltr"
          value={state.orderQuery}
          onChange={(event) => state.setOrderQuery(event.target.value)}
        />
      </div>

      <label className={styles.field}>
        <span className={styles.label}>{t('admin.audit.action')}</span>
        <select
          className={styles.select}
          value={state.action}
          onChange={(event) => state.setAction(event.target.value)}
        >
          <option value="">{t('admin.audit.actionAll')}</option>
          {AUDIT_FAMILIES.map((group) => (
            <optgroup key={group.family} label={t(`admin.audit.family.${group.family}`)}>
              {group.actions.map((code) => (
                <option key={code} value={code}>
                  {t(`admin.audit.action.${code}`)}
                </option>
              ))}
            </optgroup>
          ))}
          {UNFILED.length > 0 ? (
            <optgroup label={t(`admin.audit.family.${OTHER}`)}>
              {UNFILED.map((code) => (
                <option key={code} value={code}>
                  {t(`admin.audit.action.${code}`)}
                </option>
              ))}
            </optgroup>
          ) : null}
        </select>
      </label>

      <div className={styles.day}>
        <DateField label={t('admin.audit.from')} value={state.from} onChange={state.setFrom} />
      </div>
      <div className={styles.day}>
        <DateField label={t('admin.audit.to')} value={state.to} onChange={state.setTo} />
      </div>

      {state.filtered ? (
        <div className={styles.clear}>
          <Button variant="ghost" onClick={state.clearFilters}>
            {t('admin.audit.clearFilters')}
          </Button>
        </div>
      ) : null}
    </div>
  );
}
