import { supabaseClient } from '@/lib/supabase';
import {
  createSupabaseAnnouncementsRepository,
  type AnnouncementsRepository,
} from './announcements-repository.ts';

/**
 * Composition root. There is no fixture version on purpose: an announcement
 * that pretends to have been sent is worse than a screen that says the backend
 * is not configured, so an unconfigured build gets null and the screen refuses.
 */
export const announcementsRepository: AnnouncementsRepository | null = supabaseClient
  ? createSupabaseAnnouncementsRepository(supabaseClient)
  : null;

export { AnnouncementsError } from './announcements-repository.ts';
