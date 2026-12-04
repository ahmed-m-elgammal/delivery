import { supabaseClient } from '@/lib/supabase';
import { createSupabaseRidersRepository, emptyRidersRepository } from './riders-repository';

export const ridersRepository = supabaseClient
  ? createSupabaseRidersRepository(supabaseClient)
  : emptyRidersRepository;
