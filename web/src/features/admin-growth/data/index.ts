// The one place the growth screen picks its data source: the 0070 RPCs when
// the build has Supabase, the demo figures otherwise.
import { supabaseClient } from '@/lib/supabase';
import { adminGrowthRepository as demo } from './mock-growth-repository.ts';
import { createSupabaseGrowthRepository } from './supabase-growth-repository.ts';

export const adminGrowthRepository = supabaseClient
  ? createSupabaseGrowthRepository(supabaseClient)
  : demo;
