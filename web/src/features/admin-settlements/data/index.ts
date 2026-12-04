import { supabaseClient } from '@/lib/supabase';
import { createSupabaseSettlementsRepository, emptySettlementsRepository } from './settlements-repository';

export const settlementsRepository = supabaseClient
  ? createSupabaseSettlementsRepository(supabaseClient)
  : emptySettlementsRepository;
