'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import type { AdminSettingsState } from '../useAdminSettings';
import { SettingsCard } from './SettingsCard';
import { SettingsHistory } from './SettingsHistory';
import { SettingsTabs } from './SettingsTabs';
import styles from './settings.module.css';

export function SettingsView({ state }: { state: AdminSettingsState }) {
  const { t } = useI18n();

  if (state.status === 'loading') {
    return (
      <div className={styles.page}>
        <p className={styles.note}>{t('common.loading')}</p>
      </div>
    );
  }
  if (state.status === 'error') {
    return (
      <div className={styles.page}>
        <EmptyState title={t('admin.settings.error')} hint={t('admin.settings.errorHint')} />
        <Button variant="secondary" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }

  return (
    <div className={styles.page}>
      <p className={styles.note}>{t('admin.settings.subtitle')}</p>
      <div className={styles.layout}>
        <SettingsTabs state={state} />
        <div className={styles.panel} id="settings-panel" role="tabpanel" aria-labelledby={`settings-tab-${state.tab}`}>
          {state.tab === 'history' ? (
            <SettingsHistory entries={state.history} />
          ) : (
            <SettingsCard key={state.tab} group={state.tab} state={state} />
          )}
        </div>
      </div>
    </div>
  );
}
