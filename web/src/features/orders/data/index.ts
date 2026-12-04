import { supabaseClient } from '@/lib/supabase';
import type { OrdersRepository } from '../domain/orders-repository';
import { MockOrdersRepository } from './mock-orders-repository';
import { createSupabaseOrdersRepository } from './supabase-orders-repository';

/** Composition root: real Supabase data when configured, fixtures only in a demo build. */
export const ordersRepository: OrdersRepository = supabaseClient
  ? createSupabaseOrdersRepository(supabaseClient)
  : new MockOrdersRepository();
