// Adding a shop and its login, out of the hook so the order can be tested
// without a browser: the shop first, then the list is told about it, then the
// login. The two halves are separate calls - the dashboard's own
// admin_create_vendor and the create-vendor-login function - so the screen has
// to be able to say which half happened.
import {
  VendorLoginError,
  type VendorLogin,
  type VendorLoginFailure,
} from '../domain/vendor-login.ts';
import type { AdminVendorsRepository } from '../domain/vendors-repository.ts';
import {
  validateNewVendor,
  VendorsError,
  type NewVendor,
  type VendorFailure,
} from '../domain/vendors.ts';

/** What the add-vendor form hands over with the shop: its login. */
export interface VendorLoginInput {
  /** Generated in the form and shown to the admin before he confirms. */
  password: string;
  /** An address the admin named instead: that login is linked, none is made. */
  existingEmail?: string;
}

/**
 * What adding a shop produced, stage by stage. A shop with no login is a shop to
 * try again, not a lost vendor, and the screen words the two apart.
 */
export type CreateOutcome =
  | { stage: 'done'; vendorId: string; login: VendorLogin }
  | { stage: 'vendor'; failure: VendorFailure }
  | {
    stage: 'login';
    vendorId: string;
    failure: VendorLoginFailure;
    /** The address the server made and could not remove, when it says so. */
    keptEmail: string | null;
  };

/** The repository work this needs, so a test can hand in its own. */
type LoginRepo = Pick<AdminVendorsRepository, 'create' | 'createOwnerLogin'>;

/** The login half on its own: the shop is already there when this runs. */
export async function linkLogin(
  repo: LoginRepo,
  vendorId: string,
  login: VendorLoginInput,
): Promise<CreateOutcome> {
  try {
    const made = await repo.createOwnerLogin(vendorId, login);
    return { stage: 'done', vendorId, login: made };
  } catch (error) {
    return {
      stage: 'login',
      vendorId,
      failure: error instanceof VendorLoginError ? error.code : 'failed',
      keptEmail: error instanceof VendorLoginError ? error.email : null,
    };
  }
}

/**
 * The shop, then its login. `shopMade` is called the moment the shop is in the
 * database and before the login is attempted, so the list shows the shop
 * whatever happens next: an admin who cannot see it cannot tell whether adding
 * it worked.
 */
export async function createShopAndLogin(
  repo: LoginRepo,
  vendor: NewVendor,
  login: VendorLoginInput,
  shopMade: (vendorId: string) => void,
): Promise<CreateOutcome> {
  const invalid = validateNewVendor(vendor);
  if (invalid) return { stage: 'vendor', failure: invalid };
  let vendorId: string;
  try {
    vendorId = await repo.create(vendor);
  } catch (error) {
    return { stage: 'vendor', failure: error instanceof VendorsError ? error.code : 'failed' };
  }
  shopMade(vendorId);
  return await linkLogin(repo, vendorId, login);
}

/**
 * What the retry sends. A login the server made and could not remove is not made
 * again: the retry links the address the server named, so a second attempt
 * cannot leave a third login with a number on it.
 */
export function loginForRetry(
  outcome: CreateOutcome,
  login: VendorLoginInput,
): VendorLoginInput {
  if (outcome.stage === 'login' && outcome.failure === 'loginKept' && outcome.keptEmail) {
    return { password: '', existingEmail: outcome.keptEmail };
  }
  return login;
}

/** Which name the preview is built from: the shop that was made, once it exists. */
export function previewShop(
  draft: { nameEn: string; slug: string },
  submitted: { nameEn: string; slug: string } | null,
  shopExists: boolean,
): { nameEn: string; slug: string } {
  return shopExists && submitted ? submitted : draft;
}
