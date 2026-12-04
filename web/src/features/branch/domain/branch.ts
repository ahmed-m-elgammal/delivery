// The branch: where it is, how to reach it, how long the kitchen needs, and the
// days it does not trade at all.
//
// The field set follows schema-v1 section 2: vendor_branches carries name,
// address, phones, location, prep_time_min and is_active, and branch_closures
// carries the holidays. Opening hours are not here, because they have their own
// screen and their own table (branch_hours).
//
// Branch name, address and closure reasons are the vendor's own words, so they
// carry both languages the way the menu items do, not a translated label. The
// screen keeps them as separate strings; the repository maps nameAr/nameEn to
// {"ar": ..., "en": ...} when it reads and writes the row (migration 0051).

export interface BranchClosure {
  id: string;
  /** First day the branch is closed, as an ISO day. */
  startsAt: string;
  /** Last day it is closed, as an ISO day. Single-day closures repeat the day. */
  endsAt: string;
  reasonAr: string;
  reasonEn: string;
}

export interface Branch {
  id: string;
  nameAr: string;
  nameEn: string;
  addressAr: string;
  addressEn: string;
  /** Numbers in international form, shown with call and WhatsApp actions. */
  phones: string[];
  /** Minutes the kitchen needs before an order is ready. */
  prepTimeMin: number;
  /**
   * is_active: whether the branch shows on the customer app at all. It is read
   * only here: hiding a branch is a Marketak decision, so the screen shows the
   * value instead of offering a switch, and opening hours keep their own
   * on/off on the Hours and busy screen.
   */
  isActive: boolean;
  closures: BranchClosure[];
}

/** The shortest and longest prep time the stepper offers, in minutes. */
export const PREP_TIME_MIN = 5;
export const PREP_TIME_MAX = 120;
export const PREP_TIME_STEP = 5;

/** Clamps a prep time to the range the stepper offers. */
export function clampPrepTime(minutes: number): number {
  if (minutes < PREP_TIME_MIN) return PREP_TIME_MIN;
  if (minutes > PREP_TIME_MAX) return PREP_TIME_MAX;
  return minutes;
}

/** A number a phone can be dialled or messaged on: digits only, no plus. */
export function dialablePhone(phone: string): string {
  return phone.replace(/[^0-9]/g, '');
}

const ARABIC_INDIC = '٠١٢٣٤٥٦٧٨٩';
const EASTERN_ARABIC_INDIC = '۰۱۲۳۴۵۶۷۸۹';

/** The most numbers a branch keeps; the same limit the server enforces. */
export const MAX_PHONES = 5;

/**
 * A phone as it is stored: Western digits, an optional leading plus, no spaces
 * or dashes. Arabic-Indic digits typed on an Arabic keyboard become 0-9.
 */
export function normalizePhone(input: string): string {
  return input
    .replace(/[٠-٩]/g, (digit) => String(ARABIC_INDIC.indexOf(digit)))
    .replace(/[۰-۹]/g, (digit) => String(EASTERN_ARABIC_INDIC.indexOf(digit)))
    .replace(/[\s-]/g, '');
}

export function isValidPhone(phone: string): boolean {
  return /^\+?[0-9]{7,15}$/.test(phone);
}

/** The values the server takes on save. */
export interface BranchInput {
  nameAr: string;
  nameEn: string;
  addressAr: string;
  addressEn: string;
  phones: string[];
  prepTimeMin: number;
}

export type BranchFailure =
  | 'notSignedIn'
  | 'notAllowed'
  | 'branchNotFound'
  | 'invalidName'
  | 'invalidAddress'
  | 'invalidPhones'
  | 'invalidPrepTime'
  | 'failed';

/** The codes update_vendor_branch (0051) raises, as the screen names them. */
const FAILURE_BY_CODE: Record<string, BranchFailure> = {
  not_signed_in: 'notSignedIn',
  not_your_branch: 'notAllowed',
  branch_not_found: 'branchNotFound',
  invalid_name: 'invalidName',
  invalid_address: 'invalidAddress',
  invalid_phones: 'invalidPhones',
  invalid_prep_time: 'invalidPrepTime',
};

/** 'update_branch:invalid_name' becomes a code the screen localizes. */
export function branchFailureFor(message: string | undefined): BranchFailure {
  const code = (message ?? '').split(':')[1]?.trim();
  return (code && FAILURE_BY_CODE[code]) || 'failed';
}

/** Checks the form before it is sent, with the same rules the server applies. */
export function validateBranch(input: BranchInput): BranchFailure | null {
  if (input.nameAr.trim() === '' && input.nameEn.trim() === '') return 'invalidName';
  if (input.phones.length > MAX_PHONES || !input.phones.every(isValidPhone)) return 'invalidPhones';
  return null;
}
