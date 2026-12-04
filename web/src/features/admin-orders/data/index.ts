// The one place the orders screens pick their data source: the signed-in
// admin's Supabase session when the build has a backend, the demo data
// otherwise (docs/dashboard-realtime.md).
import { supabaseClient } from '@/lib/supabase';
import type { AdminOrdersRepository } from '../domain/orders-repository';
import { adminOrdersRepository as demoRepository } from './mock-orders-repository';
import { createSupabaseAdminOrdersRepository } from './supabase-orders-repository';

export const adminOrdersRepository: AdminOrdersRepository = supabaseClient
  ? createSupabaseAdminOrdersRepository(supabaseClient)
  : demoRepository;
