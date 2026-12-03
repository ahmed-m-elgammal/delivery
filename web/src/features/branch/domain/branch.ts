// The branch: where it is, how to reach it, how long the kitchen needs, and the
// days it does not trade at all.
//
// The field set follows schema-v1 section 2: vendor_branches carries name,
// address, phones, location, prep_time_min and is_active, and branch_closures
// carries the holidays. Opening hours are not here, because they have their own
// screen and their own table (branch_hours). The fixture below is what the
// review build reads until the branch API is wired.
//
// Branch name, address and closure reasons are the vendor's own words, so they
// carry both languages the way the menu items do, not a translated label.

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
  closures: BranchClosure[];
}

/** The shortest and longest prep time the stepper offers, in minutes. */
export const PREP_TIME_MIN = 5;
export const PREP_TIME_MAX = 120;
export const PREP_TIME_STEP = 5;

export const BRANCH: Branch = {
  id: 'br-1',
  nameAr: 'أبو طارق - السلام',
  nameEn: 'Abu Tarek - El Salam',
  addressAr: '٧ شارع التحرير، السلام، القاهرة',
  addressEn: '7 El Tahrir St, El Salam, Cairo',
  phones: ['+201025846123'],
  prepTimeMin: 25,
  closures: [
    {
      id: 'cl-1',
      startsAt: '2027-01-07',
      endsAt: '2027-01-07',
      reasonAr: 'عيد الميلاد المجيد',
      reasonEn: 'Coptic Christmas',
    },
  ],
};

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
