import type { Branding, BrandingKind } from '../domain/branding.ts';
import { withKey } from '../domain/branding.ts';
import type { BrandingRepository } from './branding-repository.ts';

/**
 * The review build, with no backend: the two keys held in memory. A save moves
 * them, so the screen behaves, and nothing leaves the tab.
 */
export function createFixtureBrandingRepository(): BrandingRepository {
  let branding: Branding = { logoKey: '', coverKey: '' };
  return {
    async load() {
      return { ...branding };
    },
    async save(_vendorId, kind: BrandingKind, key: string | null) {
      branding = withKey(branding, kind, key ?? '');
      return key ?? '';
    },
  };
}
