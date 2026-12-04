import { supabaseClient } from '@/lib/supabase';
import type { BusyRepository } from './busy-repository';
import { createSupabaseBusyRepository, MockBusyRepository } from './busy-repository';
import { createFixtureHoursRepository } from './fixture-hours-repository';
import { createSupabaseHoursRepository, type HoursRepository } from './hours-repository';

export const hoursRepository: HoursRepository = supabaseClient
  ? createSupabaseHoursRepository(supabaseClient)
  : createFixtureHoursRepository();

/** The pause switch (0057): the server's, or memory in a demo build. */
export const busyRepository: BusyRepository = supabaseClient
  ? createSupabaseBusyRepository(supabaseClient)
  : new MockBusyRepository();

export type { BusyRepository, BusyState } from './busy-repository';
export { BusyError } from './busy-repository';
export type { HoursRepository, NewClosure, WeekRowInput } from './hours-repository';
export { HoursError } from './hours-repository';
