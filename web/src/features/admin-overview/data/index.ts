// The one place the overview screen picks its data source: the server
// aggregate when the build has Supabase, the demo numbers otherwise.
import { supabaseClient } from '@/lib/supabase';
import { adminOverviewRepository as demo, OVERVIEW_DAYS } from './mock-overview-repository';
import { createSupabaseOverviewRepository } from './supabase-overview-repository';

export const adminOverviewRepository = supabaseClient
  ? createSupabaseOverviewRepository(supabaseClient, OVERVIEW_DAYS)
  : demo;
