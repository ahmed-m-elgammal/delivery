import { supabaseClient } from '@/lib/supabase';
import { demoSettlementsRepository } from './demo-settlements-repository';
import { createSupabaseSettlementsRepository } from './settlements-repository';

export const settlementsRepository = supabaseClient
  ? createSupabaseSettlementsRepository(supabaseClient)
  : demoSettlementsRepository;
