// English copy for the offers screen: what a shop is offering, and where each
// claim stands. Mirrors ar-vendor-offers.ts; both ship in the same commit
// (AGENTS.md rule 2).
export const enVendorOffers: Record<string, string> = {
  'nav.offers': 'Offers',
  'offers.title': 'Offers',
  'offers.formTitle': 'New offer',
  'offers.formHint':
    'Both languages, 60 characters each. An admin reviews every offer before it appears in the offers rail on the customer home screen, and it disappears by itself when it ends.',
  'offers.labelEn': 'Offer in English',
  'offers.labelAr': 'Offer in Arabic',
  'offers.startsAt': 'Starts',
  'offers.endsAt': 'Ends',
  'offers.submit': 'Send for review',
  'offers.submitting': 'Sending…',
  'offers.sent': 'Sent. An admin reviews it before customers see it.',
  'offers.listTitle': 'Your offers',
  'offers.loading': 'Loading your offers…',
  'offers.empty': 'No offers yet.',
  'offers.window': 'Runs',
  'offers.reviewerNote': 'Reviewer',
  'offers.status.pending': 'Waiting for review',
  'offers.status.live': 'Live now',
  'offers.status.ended': 'Ended',
  'offers.status.rejected': 'Rejected',
  'offers.error.labelNeedsBothLanguages': 'Write the offer in both languages.',
  'offers.error.labelTooLong': 'Keep each language under 60 characters.',
  'offers.error.invalidWindow': 'The end has to come after the start.',
  'offers.error.alreadyOver': 'That window has already passed.',
  'offers.error.notYourVendor': 'This store is not yours to change.',
  'offers.error.notSignedIn': 'Sign in again to send an offer.',
  'offers.error.oneLiveOfferPerShop':
    'This store already has an offer running. Wait for it to end, or ask the admin to end it, then send this one.',
  'offers.error.alreadyReviewed': 'That offer has already been reviewed.',
  'offers.error.onlyAnAdminReviews': 'Only an admin can review an offer.',
  'offers.error.notFound': 'That offer is gone.',
  'offers.error.failed': 'That did not go through. Try again.',
};
