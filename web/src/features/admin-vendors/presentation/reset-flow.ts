// The reset half of a shop's login, out of the hook so the outcome can be tested
// without a browser: one call to the reset-vendor-password function, and the two
// things it can produce.
import { VendorResetError, type VendorResetFailure } from '../domain/vendor-reset.ts';
import type { AdminVendorsRepository } from '../domain/vendors-repository.ts';

/** What resetting produced: the password is set, or the reason it is not. */
export type ResetOutcome =
  | { stage: 'done'; email: string | null }
  | { stage: 'failed'; failure: VendorResetFailure };

/**
 * The login the reset would change, read before the button. A read that never
 * answered is `readFailed` and not `failed`: no password was attempted, and the
 * sentence the admin reads must not say one was.
 */
export async function readShopOwnerLogin(
  repo: ResetRepo,
  vendorId: string,
): Promise<ResetOutcome> {
  try {
    const answer = await repo.ownerLogin(vendorId);
    return { stage: 'done', email: answer.email };
  } catch (error) {
    return {
      stage: 'failed',
      failure: error instanceof VendorResetError ? error.code : 'readFailed',
    };
  }
}

/** The repository work this needs, so a test can hand in its own. */
type ResetRepo = Pick<AdminVendorsRepository, 'resetOwnerPassword' | 'ownerLogin'>;

export async function resetShopOwnerPassword(
  repo: ResetRepo,
  vendorId: string,
  password: string,
): Promise<ResetOutcome> {
  try {
    const answer = await repo.resetOwnerPassword(vendorId, password);
    return { stage: 'done', email: answer.email };
  } catch (error) {
    return {
      stage: 'failed',
      failure: error instanceof VendorResetError ? error.code : 'failed',
    };
  }
}
