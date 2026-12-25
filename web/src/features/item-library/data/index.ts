import { supabaseClient } from '@/lib/supabase';
import { createFixtureLibraryRepository } from './fixture-library-repository';
import { createSupabaseLibraryRepository, type LibraryRepository } from './library-repository';

/** A configured build reads the library on the vendor's own session; a demo build reads the fixture. */
export const libraryRepository: LibraryRepository = supabaseClient
  ? createSupabaseLibraryRepository(supabaseClient)
  : createFixtureLibraryRepository();

/**
 * Where a library product's picture is read from: the same gateway the item
 * photos come from, whose /library/ route serves our own product pictures. Empty
 * in a build with no gateway, and then a card draws its placeholder.
 */
export const libraryPhotoBaseUrl: string = process.env.NEXT_PUBLIC_MENU_PHOTOS_URL ?? '';

export { LibraryError } from './library-repository';
export type { LibraryFailure, LibraryPage, LibraryQuery, LibraryRepository } from './library-repository';
