import { supabaseClient } from '@/lib/supabase';
import { createFixtureHoursRepository } from './fixture-hours-repository';
import { createSupabaseHoursRepository, type HoursRepository } from './hours-repository';

export const hoursRepository: HoursRepository = supabaseClient
  ? createSupabaseHoursRepository(supabaseClient)
  : createFixtureHoursRepository();

export type { HoursRepository, NewClosure, WeekRowInput } from './hours-repository';
export { HoursError } from './hours-repository';
