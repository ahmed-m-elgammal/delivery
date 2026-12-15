import type { SupabaseClient } from '@supabase/supabase-js';
import {
  brandingFailureFor,
  type Branding,
  type BrandingFailure,
  type BrandingKind,
} from '../domain/branding.ts';

export class BrandingError extends Error {
  readonly code: BrandingFailure;
  constructor(code: BrandingFailure) {
    super(code);
    this.code = code;
  }
}

export interface BrandingRepository {
  /** The two keys on the vendor's own row. Empty strings when a slot is unset. */
  load(vendorId: string): Promise<Branding>;
  /** Writes one slot; a null key clears it and the customer app draws the placeholder. */
  save(vendorId: string, kind: BrandingKind, key: string | null): Promise<string>;
}

const text = (value: unknown): string => (typeof value === 'string' ? value : '');

/**
 * Runs on the signed-in vendor's own session. Reading the row is allowed by the
 * vendors read policy (0017, is_vendor_member); writing is only
 * set_vendor_branding (0189), which limits the vendor to its own two columns.
 */
export function createSupabaseBrandingRepository(client: SupabaseClient): BrandingRepository {
  async function read(vendorId: string): Promise<Branding> {
    const { data, error } = await client
      .from('vendors')
      .select('logo_key, cover_key')
      .eq('id', vendorId)
      .maybeSingle();
    if (error) throw new BrandingError('failed');
    if (!data) throw new BrandingError('vendorNotFound');
    const row = data as { logo_key?: unknown; cover_key?: unknown };
    return { logoKey: text(row.logo_key), coverKey: text(row.cover_key) };
  }

  return {
    load: read,
    async save(vendorId, kind, key) {
      const { data, error } = await client.rpc('set_vendor_branding', {
        p_vendor_id: vendorId,
        p_kind: kind,
        p_key: key,
      });
      if (error) throw new BrandingError(brandingFailureFor(error.message));
      return text(data);
    },
  };
}
