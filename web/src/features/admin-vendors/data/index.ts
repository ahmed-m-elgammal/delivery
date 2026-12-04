// The one place the vendors screen picks its data source: the admin functions
// when the build has Supabase, the demo list otherwise.
import { supabaseClient } from '@/lib/supabase';
import { adminVendorsRepository as demo } from './mock-vendors-repository';
import { createSupabaseVendorsRepository } from './supabase-vendors-repository';

export const adminVendorsRepository = supabaseClient ? createSupabaseVendorsRepository(supabaseClient) : demo;
