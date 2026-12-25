'use client';

import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { Tabs } from '@/components/ui/Tabs';
import { TextField } from '@/components/ui/TextField';
import { countNoun } from '@/features/admin-ops/domain/counts-copy';
import { useI18n } from '@/i18n';
import { formatStamp } from '@/lib/format.ts';
import { emptyDraft, type AnnouncementDraft } from '../../domain/announcement.ts';
import type { AnnouncementsState } from '../useAnnouncements.ts';
import { SentList } from './SentList.tsx';

const TAB_BASE = 'admin-notifications';

/** The same limits send_announcement enforces (0340). */
const TITLE_MAX = 120;
const BODY_MAX = 500;
const IMAGE_MAX = 500;

/**
 * The composer. Two tabs: writing one, and everything already written.
 *
 * A push cannot be recalled, so the screen is deliberately slower than the
 * server: both languages are required before the button does anything, the
 * reach is the server's number, a big send asks for the number to be typed, and
 * a send waits its minute with the way to call it back on screen.
 */
export function NotificationsView({
  state,
  initialDraft,
  initialTab = 'compose',
}: {
  state: AnnouncementsState;
  /** A screen test or a preview opens on a filled form; the console opens empty. */
  initialDraft?: AnnouncementDraft;
  initialTab?: 'compose' | 'sent';
}) {
  const { t, locale } = useI18n();
  const phones = (n: number) => countNoun(t, locale, n, 'phone');
  const [tab, setTab] = useState<string>(initialTab);
  const [draft, setDraft] = useState<AnnouncementDraft>(initialDraft ?? emptyDraft);
  const [typed, setTyped] = useState('');

  const set = (field: keyof AnnouncementDraft) => (value: string) =>
    setDraft((current) => ({ ...current, [field]: value }));

  const complete =
    draft.titleAr.trim() !== '' &&
    draft.titleEn.trim() !== '' &&
    draft.bodyAr.trim() !== '' &&
    draft.bodyEn.trim() !== '';
  const asking = state.outcome?.needsConfirmation === true;
  // the confirmation is the reach itself, typed: any non-empty text is not a
  // confirmation of anything
  const typedRight = typed.trim() === String(state.outcome?.reach ?? '');
  const written = state.outcome?.announcementId !== undefined;

  const send = async () => {
    await state.send(draft, asking && typedRight);
    setTyped('');
  };

  return (
    <>
      <Tabs
        items={[
          { key: 'compose', label: t('adminNotifications.tabCompose') },
          { key: 'sent', label: t('adminNotifications.tabSent') },
        ]}
        activeKey={tab}
        onSelect={setTab}
        label={t('adminNotifications.tabsLabel')}
        idBase={TAB_BASE}
      />

      {tab === 'compose' ? (
        <section aria-labelledby={`${TAB_BASE}-tab-compose`} role="tabpanel" id={`${TAB_BASE}-panel-compose`}>
          <p>{t('adminNotifications.reach', { phones: phones(state.reach?.devices ?? 0) })}</p>
          <p>{t('adminNotifications.reachSplit', {
            ar: state.reach?.ar ?? 0,
            en: state.reach?.en ?? 0,
          })}</p>

          <TextField label={t('adminNotifications.titleAr')} maxLength={TITLE_MAX} value={draft.titleAr} onChange={(e) => set('titleAr')(e.target.value)} />
          <TextField label={t('adminNotifications.titleEn')} maxLength={TITLE_MAX} value={draft.titleEn} onChange={(e) => set('titleEn')(e.target.value)} />
          <TextField label={t('adminNotifications.bodyAr')} maxLength={BODY_MAX} value={draft.bodyAr} onChange={(e) => set('bodyAr')(e.target.value)} />
          <TextField label={t('adminNotifications.bodyEn')} maxLength={BODY_MAX} value={draft.bodyEn} onChange={(e) => set('bodyEn')(e.target.value)} />
          <TextField
            label={t('adminNotifications.image')}
            maxLength={IMAGE_MAX}
            value={draft.imageUrl}
            onChange={(e) => set('imageUrl')(e.target.value)}
            inputMode="url"
          />
          <p>{t('adminNotifications.imageHint')}</p>

          {!complete ? <p role="status">{t('adminNotifications.bothLanguages')}</p> : null}
          {state.error ? <p role="alert">{t(`adminNotifications.error.${state.error}`)}</p> : null}
          {state.outcome?.refused === 'no_devices' ? (
            <p role="alert">{t('adminNotifications.refusedNoDevices')}</p>
          ) : null}

          {asking ? (
            <div>
              <p role="alert">
                {t('adminNotifications.confirmAsk', {
                  phones: phones(state.outcome?.reach ?? 0),
                  threshold: state.outcome?.threshold ?? 0,
                })}
              </p>
              <TextField
                label={t('adminNotifications.confirmField')}
                value={typed}
                onChange={(e) => setTyped(e.target.value)}
                inputMode="numeric"
              />
            </div>
          ) : null}

          {written ? (
            <p role="status">
              {t('adminNotifications.written', {
                at: formatStamp(state.outcome?.scheduledFor, locale) ?? t('adminNotifications.noSchedule'),
                phones: phones(state.outcome?.reach ?? 0),
              })}
            </p>
          ) : null}

          <Button
            variant="primary"
            disabled={!complete || state.busy || (asking && !typedRight)}
            onClick={send}
          >
            {asking ? t('adminNotifications.confirmSend') : t('adminNotifications.send')}
          </Button>
          {written && state.outcome?.announcementId ? (
            <Button
              variant="secondary"
              disabled={state.busy}
              onClick={() => state.cancel(state.outcome?.announcementId ?? '')}
            >
              {t('adminNotifications.cancelSend')}
            </Button>
          ) : null}
          {state.notice === 'already_gone' ? <p role="alert">{t('adminNotifications.alreadyGone')}</p> : null}
        </section>
      ) : (
        <section aria-labelledby={`${TAB_BASE}-tab-sent`} role="tabpanel" id={`${TAB_BASE}-panel-sent`}>
          <SentList state={state} />
        </section>
      )}
    </>
  );
}
