'use client';

import { Button } from '@/components/ui/Button';
import { TextField } from '@/components/ui/TextField';
import { useI18n } from '@/i18n';
import { AUDIT_ACTIONS } from '../../domain/audit';
import type { AdminAuditState } from '../useAdminAudit';
import styles from './audit.module.css';

/** Who did it, what they did, and when: the three filters the trail needs. */
export function AuditFilters({ state }: { state: AdminAuditState }) {
  const { t } = useI18n();
  const showMatches = state.actor === null && state.actorMatches.length > 0;

  return (
    <div className={styles.toolbar}>
      <div className={styles.actorBox}>
        <TextField
          label={t('admin.audit.actor')}
          placeholder={t('admin.audit.actorHint')}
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
          <div className={styles.chosen}>
            <span className={styles.chosenName}>{state.actor.name}</span>
            <Button variant="secondary" onClick={state.clearActor}>
              {t('admin.audit.actorClear')}
            </Button>
          </div>
        ) : null}
      </div>

      <label className={styles.field}>
        <span className={styles.label}>{t('admin.audit.action')}</span>
        <select
          className={styles.select}
          value={state.action}
          onChange={(event) => state.setAction(event.target.value)}
        >
          <option value="">{t('admin.audit.actionAll')}</option>
          {AUDIT_ACTIONS.map((code) => (
            <option key={code} value={code}>
              {t(`admin.audit.action.${code}`)}
            </option>
          ))}
        </select>
      </label>

      <TextField
        label={t('admin.audit.from')}
        type="date"
        value={state.from}
        max={state.to || undefined}
        onChange={(event) => state.setFrom(event.target.value)}
      />
      <TextField
        label={t('admin.audit.to')}
        type="date"
        value={state.to}
        min={state.from || undefined}
        onChange={(event) => state.setTo(event.target.value)}
      />

      {state.filtered ? (
        <Button variant="secondary" onClick={state.clearFilters}>
          {t('admin.audit.clearFilters')}
        </Button>
      ) : null}
    </div>
  );
}
