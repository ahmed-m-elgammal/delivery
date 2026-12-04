import { supabaseClient } from '@/lib/supabase';
import { createSupabasePayoutsRepository, emptyPayoutsRepository } from './payouts-repository';

export const payoutsRepository = supabaseClient
  ? createSupabasePayoutsRepository(supabaseClient)
  : emptyPayoutsRepository;
