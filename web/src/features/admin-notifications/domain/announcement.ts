/**
 * An announcement: a push an admin writes, in both languages, to every phone
 * that has the app (0340). The reach is counted by the server, never here: a
 * client's idea of how many phones there are is a guess, and the screen must
 * not promise a number it cannot know.
 */
export interface Reach {
  devices: number;
  ar: number;
  en: number;
}

export interface AnnouncementDraft {
  titleAr: string;
  titleEn: string;
  bodyAr: string;
  bodyEn: string;
  imageUrl: string;
}

export const emptyDraft = (): AnnouncementDraft => ({
  titleAr: '',
  titleEn: '',
  bodyAr: '',
  bodyEn: '',
  imageUrl: '',
});

/** What send_announcement answers: written, refused, or still needs a confirmation. */
export interface SendOutcome {
  announcementId?: string;
  dispatchId?: string;
  reach?: number;
  scheduledFor?: string;
  delaySeconds?: number;
  /** Set when the reach is at or above the threshold and nothing was written. */
  needsConfirmation?: boolean;
  threshold?: number;
  /** Set when there was nobody to tell; nothing was sent and it is recorded. */
  refused?: 'no_devices';
}

/** One row of the Sent tab, with what happened to its push. */
export interface SentAnnouncement {
  id: string;
  titleAr: string;
  titleEn: string;
  bodyAr: string;
  bodyEn: string;
  imageUrl: string | null;
  targetCount: number;
  scheduledFor: string;
  createdAt: string;
  canceledAt: string | null;
  createdBy: string | null;
  state: string | null;
  sentCount: number | null;
  droppedCount: number | null;
  failedCount: number | null;
  note: string | null;
}

export type AnnouncementFailure =
  | 'missing_language'
  | 'bad_image'
  | 'too_long'
  | 'not_admin'
  | 'not_signed_in'
  | 'not_found'
  | 'failed';

/** The screen's own error code from whatever the server said. */
export function failureFrom(message: string): AnnouncementFailure {
  if (message.includes('announcement:missing_language')) return 'missing_language';
  if (message.includes('announcement:bad_image')) return 'bad_image';
  if (message.includes('announcement:too_long')) return 'too_long';
  if (message.includes('announcement:not_admin')) return 'not_admin';
  if (message.includes('announcement:not_signed_in')) return 'not_signed_in';
  if (message.includes('announcement:not_found')) return 'not_found';
  return 'failed';
}
