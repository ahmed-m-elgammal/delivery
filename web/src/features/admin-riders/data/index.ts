import { supabaseClient } from '@/lib/supabase';
import { demoRidersRepository } from './demo-riders-repository';
import { createSupabaseRidersRepository, emptyRidersRepository } from './riders-repository';

export const ridersRepository = supabaseClient
  ? createSupabaseRidersRepository(supabaseClient)
  : demoRidersRepository;

/** Kept for the build that has no data at all; the demo uses the queue above. */
export { emptyRidersRepository };
