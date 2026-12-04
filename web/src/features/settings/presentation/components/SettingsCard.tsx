'use client';

import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import { definitionFor, definitionsFor, type SettingGroup } from '../../domain/setting-definitions';
import type { AdminSettingsState } from '../useAdminSettings';
import { SettingControl } from './SettingControl';
import styles from './settings.module.css';

/** One group of settings with a single save for the whole card. */
export function SettingsCard({ group, state }: { group: SettingGroup; state: AdminSettingsState }) {
  const { t } = useI18n();
  const saving = state.isSaving(group);
  const notice = state.noticeFor(group);
  const dirty = state.isDirty(group);
  const failedLabel =
    notice?.key && definitionFor(notice.key) ? t(`admin.settings.s.${notice.key}.label`) : '';

  return (
    <section className={styles.card} aria-labelledby={`settings-${group}`}>
      <header className={styles.cardHead}>
        <h2 className={styles.cardTitle} id={`settings-${group}`}>
          {t(`admin.settings.group.${group}.title`)}
        </h2>
        <p className={styles.cardHint}>{t(`admin.settings.group.${group}.hint`)}</p>
      </header>

      <ul className={styles.rows}>
        {definitionsFor(group).map((def) => (
          <li key={def.key} className={styles.row}>
            <div className={styles.rowText}>
              <span className={styles.rowLabel}>{t(`admin.settings.s.${def.key}.label`)}</span>
              <span className={styles.rowHint}>{t(`admin.settings.s.${def.key}.hint`)}</span>
            </div>
            <SettingControl
              def={def}
              draft={state.draftFor(def)}
              error={state.errorFor(def)}
              disabled={saving}
              onChange={(draft) => state.setDraft(def, draft)}
            />
          </li>
        ))}
      </ul>

      <footer className={styles.cardFoot}>
        <p
          className={notice?.kind === 'error' ? styles.noticeError : styles.noticeOk}
          role={notice?.kind === 'error' ? 'alert' : 'status'}
        >
          {notice?.kind === 'saved' ? t('admin.settings.saved') : null}
          {notice?.kind === 'error' ? t(`admin.settings.fail.${notice.failure ?? 'failed'}`, { label: failedLabel }) : null}
        </p>
        <div className={styles.actions}>
          {dirty ? (
            <Button variant="ghost" disabled={saving} onClick={() => state.discard(group)}>
              {t('admin.settings.discard')}
            </Button>
          ) : null}
          <Button disabled={!state.canSave(group)} onClick={() => state.save(group)}>
            {saving ? t('admin.settings.saving') : t('admin.settings.save')}
          </Button>
        </div>
      </footer>
    </section>
  );
}
