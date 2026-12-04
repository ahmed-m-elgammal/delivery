// The one place the board picks its data source: Supabase Realtime on the
// signed-in admin's session when the build has a backend, demo data otherwise.
import { supabaseClient } from '@/lib/supabase';
import type { AdminBoardRepository } from '../domain/board-repository';
import { adminBoardRepository as demoRepository } from './mock-board-repository';
import { createSupabaseBoardRepository } from './supabase-board-repository';

export const adminBoardRepository: AdminBoardRepository = supabaseClient
  ? createSupabaseBoardRepository(supabaseClient)
  : demoRepository;
