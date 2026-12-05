import { supabaseClient } from '@/lib/supabase';
import { createSupabasePayoutsRepository, demoPayoutsRepository } from './payouts-repository';

export const payoutsRepository = supabaseClient
  ? createSupabasePayoutsRepository(supabaseClient)
  : demoPayoutsRepository;
