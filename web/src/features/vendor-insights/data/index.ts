import { supabaseClient } from '@/lib/supabase';
import { createSupabaseInsightsRepository, emptyInsightsRepository } from './insights-repository';

export const insightsRepository = supabaseClient
  ? createSupabaseInsightsRepository(supabaseClient)
  : emptyInsightsRepository;
