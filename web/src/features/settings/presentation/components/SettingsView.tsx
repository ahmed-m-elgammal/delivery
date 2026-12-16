'use client';

// Every Rule 5 value, one group at a time. The screen is a strip of groups over
// one card, so an admin reads a single subject instead of scrolling eight of
// them, and the change log is one of the groups rather than a second screen.
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { Skeleton } from '@/components/ui/Skeleton';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import type { AdminSettingsState } from '../useAdminSettings';
import { SettingsCard } from './SettingsCard';
import { SettingsHistory } from './SettingsHistory';
import { SettingsTabs } from './SettingsTabs';

export function SettingsView({ state }: { state: AdminSettingsState }) {
  const { t } = useI18n();

  if (state.status === 'loading') {
    return (
      <div className={layout.page}>
        <Skeleton lines={1} />
        <Skeleton lines={6} title={false} />
      </div>
    );
  }
  if (state.status === 'error') {
    return (
      <div className={layout.page}>
        <EmptyState
          title={t('admin.settings.error')}
          hint={t('admin.settings.errorHint')}
          action={
            <Button variant="secondary" onClick={state.reload}>
              {t('common.retry')}
            </Button>
          }
        />
      </div>
    );
  }

  return (
    <div className={layout.page}>
      <SettingsTabs state={state} />
      <div
        id="settings-panel"
        role="tabpanel"
        aria-labelledby={`settings-tab-${state.tab}`}
        className={layout.stack}
      >
        {state.tab === 'history' ? (
          <SettingsHistory entries={state.history} />
        ) : (
          <SettingsCard key={state.tab} group={state.tab} state={state} />
        )}
      </div>
    </div>
  );
}
