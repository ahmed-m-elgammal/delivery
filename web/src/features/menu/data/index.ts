import { supabaseClient } from '@/lib/supabase';
import { createFixtureMenuRepository } from './fixture-menu-repository';
import { createSupabaseMenuRepository, type MenuRepository } from './menu-repository';

export const menuRepository: MenuRepository = supabaseClient
  ? createSupabaseMenuRepository(supabaseClient)
  : createFixtureMenuRepository();

export { MenuError } from './menu-repository';
export type { MenuFailure, MenuRepository } from './menu-repository';
