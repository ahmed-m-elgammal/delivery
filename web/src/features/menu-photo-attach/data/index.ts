import { itemPhotoBaseUrl, itemPhotoGateway } from '@/features/menu/data';
import { supabaseClient } from '@/lib/supabase';
import { createSupabasePhotoAttachGateway, type PhotoAttachGateway } from './attach-gateway';
import { createFixturePhotoAttachGateway } from './fixture-photo-attach-gateway';

/**
 * Null when the build has no Supabase config or no picture storage: the screen
 * says pictures cannot be attached here instead of offering a button that
 * cannot work.
 */
/**
 * One picture, asked of the shop's own read route: 200 means it is there, 404
 * means it is not, and anything else (no session, throttled, a worker error) is
 * 'error' - never 'absent', because a run over 3,918 rows must not turn a spent
 * session into "your pictures are missing".
 */
async function checkKey(key: string): Promise<'present' | 'absent' | 'error'> {
  if (!supabaseClient || itemPhotoBaseUrl === '') return 'error';
  const { data } = await supabaseClient.auth.getSession();
  const token = data.session?.access_token;
  if (!token) return 'error';
  try {
    const response = await fetch(`${itemPhotoBaseUrl}/photos/${key}`, {
      headers: { authorization: `Bearer ${token}` },
    });
    if (response.ok) return 'present';
    return response.status === 404 ? 'absent' : 'error';
  } catch {
    return 'error';
  }
}

export const photoAttachGateway: PhotoAttachGateway | null = supabaseClient
  ? itemPhotoGateway
    ? createSupabasePhotoAttachGateway(supabaseClient, checkKey)
    : null
  : createFixturePhotoAttachGateway();

export { AttachError } from './attach-gateway';
export type { AttachFailure, PhotoAttachGateway } from './attach-gateway';
