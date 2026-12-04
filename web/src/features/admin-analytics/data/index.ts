// The one place the analytics screen picks its data source: the 0068 RPCs when
// the build has Supabase, the demo figures otherwise.
import { supabaseClient } from '@/lib/supabase';
import { adminAnalyticsRepository as demo } from './mock-analytics-repository.ts';
import { createSupabaseAnalyticsRepository } from './supabase-analytics-repository.ts';

export const adminAnalyticsRepository = supabaseClient
  ? createSupabaseAnalyticsRepository(supabaseClient)
  : demo;
