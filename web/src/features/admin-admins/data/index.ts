// The one place the admins screen picks its data source: the admin function and
// the invite function when the build has Supabase, the demo list otherwise.
import { supabaseClient } from '@/lib/supabase';
import { adminAdminsRepository as demo } from './mock-admins-repository';
import { createSupabaseAdminsRepository } from './supabase-admins-repository';

export const adminAdminsRepository = supabaseClient
  ? createSupabaseAdminsRepository(supabaseClient)
  : demo;
