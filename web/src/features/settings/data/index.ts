import { supabaseClient } from '@/lib/supabase';
import { createMockSettingsRepository } from './mock-settings-repository';
import { createSupabaseSettingsRepository } from './supabase-settings-repository';

// The one place the settings screen picks its data source: the signed-in
// admin's Supabase session on a configured build, an in-memory demo otherwise.
export const settingsRepository = supabaseClient
  ? createSupabaseSettingsRepository(supabaseClient)
  : createMockSettingsRepository();
