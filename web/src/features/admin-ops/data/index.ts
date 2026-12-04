// The one place the operations screen picks its data source: the 0069 RPCs when
// the build has Supabase, the demo figures otherwise.
import { supabaseClient } from '@/lib/supabase';
import { adminOpsRepository as demo } from './mock-ops-repository.ts';
import { createSupabaseOpsRepository } from './supabase-ops-repository.ts';

export const adminOpsRepository = supabaseClient ? createSupabaseOpsRepository(supabaseClient) : demo;
