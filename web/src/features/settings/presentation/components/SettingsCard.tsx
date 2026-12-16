'use client';

// One group of settings: its rows, then one save for the whole card. A value is
// written to the database only by that save, so the card is the unit of change.
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import layout from '@/components/ui/layout.module.css';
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
  // A card of nothing but not-live settings has nothing to save: a live-looking
  // save button under five dead rows is the same defect as a dead input.
  const rows = definitionsFor(group);
  const editable = rows.some((def) => def.notLive !== true);
  const hasNotLive = rows.some((def) => def.notLive === true);

  return (
    <section className={layout.section} aria-labelledby={`settings-${group}`}>
      <header className={styles.cardHead}>
        <h2 className={layout.sectionTitle} id={`settings-${group}`}>
          {t(`admin.settings.group.${group}.title`)}
        </h2>
        <p className={layout.sectionNote}>{t(`admin.settings.group.${group}.hint`)}</p>
        {/* said once for the card, so the rows can stay short: five copies of a
            sentence is noise, and noise is what stops the one row that matters
            from being read */}
        {hasNotLive ? (
          <p className={layout.sectionNote}>{t('admin.settings.notLive')}</p>
        ) : null}
      </header>

      <ul className={styles.rows}>
        {definitionsFor(group).map((def) => (
          <li key={def.key} className={styles.row}>
            <div className={styles.rowText}>
              <span className={styles.rowLabel}>{t(`admin.settings.s.${def.key}.label`)}</span>
              {/* A setting nothing reads gets the truth instead of its promise:
                  the hint describes an effect the product does not have yet. */}
              <span className={styles.rowHint}>
                {def.notLive
                  ? t('admin.settings.notLiveShort')
                  : t(`admin.settings.s.${def.key}.hint`)}
              </span>
            </div>
            {def.notLive ? (
              // Nothing reads it, so there is nothing to change: a disabled
              // control looks exactly like an editable one in this design, and
              // an admin who clicked it would think the screen was broken. The
              // value is shown as the value it is.
              <span className={styles.rowValue}>
                {String(state.draftFor(def) ?? '') || t('admin.settings.notSet')}
                {def.unit === 'none' ? '' : ` ${t(`admin.settings.unit.${def.unit}`)}`}
              </span>
            ) : (
              <SettingControl
                def={def}
                draft={state.draftFor(def)}
                error={state.errorFor(def)}
                disabled={saving}
                onChange={(draft) => state.setDraft(def, draft)}
              />
            )}
          </li>
        ))}
      </ul>

      {notice?.kind === 'error' ? (
        <Callout tone="danger">
          {t(`admin.settings.fail.${notice.failure ?? 'failed'}`, { label: failedLabel })}
        </Callout>
      ) : null}

      {editable ? (
        <footer className={styles.cardFoot}>
        {notice?.kind === 'saved' ? (
          <span className={styles.saved} role="status">
            {t('admin.settings.saved')}
          </span>
        ) : null}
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
      ) : null}
    </section>
  );
}
