'use client';

// The groups of settings, as one strip under a rule. A group holding an unsaved
// change carries a small mark, so an admin who moves on without saving can see
// where the change is waiting.
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import { SETTING_GROUPS } from '../../domain/setting-definitions';
import type { AdminSettingsState, SettingsTab } from '../useAdminSettings';
import styles from './settings.module.css';

const TABS: ReadonlyArray<SettingsTab> = [...SETTING_GROUPS, 'history'];

export function SettingsTabs({ state }: { state: AdminSettingsState }) {
  const { t } = useI18n();
  return (
    <div className={layout.tabs} role="tablist" aria-label={t('admin.settings.tabs')}>
      {TABS.map((tab) => {
        const active = state.tab === tab;
        const dirty = tab !== 'history' && state.isDirty(tab);
        return (
          <button
            key={tab}
            type="button"
            role="tab"
            id={`settings-tab-${tab}`}
            aria-selected={active}
            aria-controls="settings-panel"
            className={active ? `${layout.tab} ${layout.tabActive}` : layout.tab}
            onClick={() => state.setTab(tab)}
          >
            {t(`admin.settings.tab.${tab}`)}
            {dirty ? (
              <span
                className={styles.tabDot}
                role="img"
                aria-label={t('admin.settings.dirtyMark')}
              />
            ) : null}
          </button>
        );
      })}
    </div>
  );
}
