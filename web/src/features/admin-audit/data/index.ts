// The one place the audit screen picks its data source: the table on the
// admin's own session when the build has Supabase, the demo trail otherwise.
import { supabaseClient } from '@/lib/supabase';
import { adminAuditRepository as demo } from './mock-audit-repository.ts';
import { createSupabaseAuditRepository } from './supabase-audit-repository.ts';

export const adminAuditRepository = supabaseClient ? createSupabaseAuditRepository(supabaseClient) : demo;
