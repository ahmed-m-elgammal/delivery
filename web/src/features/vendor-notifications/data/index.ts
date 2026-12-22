import { supabaseClient } from '@/lib/supabase';
import type { NotificationsRepository } from '../domain/notifications-repository';
import { MockNotificationsRepository } from './mock-notifications-repository';
import { createSupabaseNotificationsRepository } from './supabase-notifications-repository';

/** Composition root: the real feed when configured, an empty one in a demo build. */
export const notificationsRepository: NotificationsRepository = supabaseClient
  ? createSupabaseNotificationsRepository(supabaseClient)
  : new MockNotificationsRepository();
