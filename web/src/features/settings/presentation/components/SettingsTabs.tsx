'use client';

import type { ReactNode } from 'react';
import {
  IconClock,
  IconFlag,
  IconGauge,
  IconPercent,
  IconPhone,
  IconPin,
  IconReceipt,
  IconTruck,
} from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import { SETTING_GROUPS } from '../../domain/setting-definitions';
import type { AdminSettingsState, SettingsTab } from '../useAdminSettings';
import styles from './settings.module.css';

const ICONS: Record<SettingsTab, ReactNode> = {
  flags: <IconFlag />,
  delivery: <IconTruck />,
  commission: <IconPercent />,
  orders: <IconReceipt />,
  scheduled: <IconPin />,
  discovery: <IconGauge />,
  limits: <IconPhone />,
  history: <IconClock />,
};

const TABS: ReadonlyArray<SettingsTab> = [...SETTING_GROUPS, 'history'];

/** One icon per group, name as tooltip and accessible label; only one group shows at a time. A dot marks unsaved edits. */
export function SettingsTabs({ state }: { state: AdminSettingsState }) {
  const { t } = useI18n();
  return (
    <div className={styles.tabs} role="tablist" aria-label={t('admin.settings.tabs')}>
      {TABS.map((tab) => {
        const active = state.tab === tab;
        const dirty = tab !== 'history' && state.isDirty(tab);
        const title = tab === 'history' ? t('admin.settings.history.title') : t(`admin.settings.group.${tab}.title`);
        return (
          <button
            key={tab}
            type="button"
            role="tab"
            id={`settings-tab-${tab}`}
            aria-selected={active}
            aria-label={title}
            title={title}
            aria-controls="settings-panel"
            className={`${styles.tab} ${active ? styles.tabActive : ''}`}
            onClick={() => state.setTab(tab)}
          >
            {ICONS[tab]}
            {dirty ? <span className={styles.tabDot} role="img" aria-label={t('admin.settings.dirtyMark')} /> : null}
          </button>
        );
      })}
    </div>
  );
}
