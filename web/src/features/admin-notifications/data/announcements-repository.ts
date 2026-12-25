import type { SupabaseClient } from '@supabase/supabase-js';
import {
  failureFrom,
  type AnnouncementDraft,
  type Reach,
  type SendOutcome,
  type SentAnnouncement,
} from '../domain/announcement.ts';

export class AnnouncementsError extends Error {
  readonly code: ReturnType<typeof failureFrom>;
  constructor(code: ReturnType<typeof failureFrom>) {
    super(code);
    this.code = code;
  }
}

export interface AnnouncementsRepository {
  /** How many phones this reaches, counted by the server. */
  reach(): Promise<Reach>;
  /** Writes the announcement and its dispatch, or asks for a confirmation. */
  send(draft: AnnouncementDraft, confirmed: boolean): Promise<SendOutcome>;
  /** Calls it back before it goes. */
  cancel(id: string): Promise<{ canceled: boolean; reason?: string }>;
  /** Everything written, newest first, with what happened to each push. */
  sent(limit?: number): Promise<SentAnnouncement[]>;
}

const num = (value: unknown): number | null =>
  value === null || value === undefined ? null : Number(value);

const text = (value: unknown): string => (typeof value === 'string' ? value : '');

function parseSent(row: Record<string, unknown>): SentAnnouncement {
  return {
    id: String(row.id),
    titleAr: text(row.title_ar),
    titleEn: text(row.title_en),
    bodyAr: text(row.body_ar),
    bodyEn: text(row.body_en),
    imageUrl: row.image_url ? String(row.image_url) : null,
    targetCount: Number(row.target_count ?? 0),
    scheduledFor: row.scheduled_for ? String(row.scheduled_for) : '',
    createdAt: String(row.created_at),
    canceledAt: row.canceled_at ? String(row.canceled_at) : null,
    createdBy: row.created_by ? String(row.created_by) : null,
    state: row.state ? String(row.state) : null,
    sentCount: num(row.sent_count),
    droppedCount: num(row.dropped_count),
    failedCount: num(row.failed_count),
    note: row.note ? String(row.note) : null,
  };
}

export function createSupabaseAnnouncementsRepository(
  client: SupabaseClient,
): AnnouncementsRepository {
  const call = async <T>(name: string, params: Record<string, unknown>): Promise<T> => {
    const { data, error } = await client.rpc(name, params);
    if (error) throw new AnnouncementsError(failureFrom(error.message));
    return data as T;
  };

  return {
    async reach() {
      const raw = await call<Record<string, unknown>>('announcement_reach', {});
      return {
        devices: Number(raw?.devices ?? 0),
        ar: Number(raw?.ar ?? 0),
        en: Number(raw?.en ?? 0),
      };
    },
    async send(draft, confirmed) {
      const raw = await call<Record<string, unknown>>('send_announcement', {
        p_title_ar: draft.titleAr,
        p_title_en: draft.titleEn,
        p_body_ar: draft.bodyAr,
        p_body_en: draft.bodyEn,
        p_image_url: draft.imageUrl.trim() === '' ? null : draft.imageUrl.trim(),
        p_confirmed: confirmed,
      });
      return {
        announcementId: raw?.announcement_id ? String(raw.announcement_id) : undefined,
        dispatchId: raw?.dispatch_id ? String(raw.dispatch_id) : undefined,
        reach: raw?.reach === undefined ? undefined : Number(raw.reach),
        scheduledFor: raw?.scheduled_for ? String(raw.scheduled_for) : undefined,
        delaySeconds: raw?.delay_seconds === undefined ? undefined : Number(raw.delay_seconds),
        needsConfirmation: raw?.needs_confirmation === true,
        threshold: raw?.threshold === undefined ? undefined : Number(raw.threshold),
        refused: raw?.refused === 'no_devices' ? 'no_devices' : undefined,
      };
    },
    async cancel(id) {
      const raw = await call<Record<string, unknown>>('cancel_announcement', { p_id: id });
      return {
        canceled: raw?.canceled === true,
        reason: raw?.reason ? String(raw.reason) : undefined,
      };
    },
    async sent(limit = 50) {
      const raw = await call<Record<string, unknown>[]>('announcements_sent', { p_limit: limit });
      return Array.isArray(raw) ? raw.map(parseSent) : [];
    },
  };
}
